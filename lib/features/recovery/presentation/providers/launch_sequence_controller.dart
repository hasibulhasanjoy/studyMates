import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../settings/domain/app_settings.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../../timer/domain/session.dart';
import '../../../timer/presentation/timer_providers.dart';
import '../../domain/auto_stop.dart';
import 'pending_session_providers.dart';
import 'recovery_providers.dart';

/// Why the launch sequence is running (ticket T-26, functional spec §8.3).
enum LaunchTrigger {
  /// The app was cold-started.
  launch,

  /// The app returned to the foreground.
  resume,
}

/// State of the one launch/resume sequence (D12).
enum LaunchSequenceStatus {
  /// No sequence has run yet. The pending banner behaves as in T-24.
  idle,

  /// A sequence is running: the pending banner is suppressed.
  running,

  /// The last sequence finished (or its steps failed); normal behavior.
  done,
}

/// Sink for sequence failures; defaults to [debugPrint], overridden in tests.
typedef LaunchSequenceLogger = void Function(String message);

final Provider<LaunchSequenceLogger> launchSequenceLoggerProvider =
    Provider<LaunchSequenceLogger>((Ref ref) => debugPrint);

/// Re-evaluates the T-24 pending provider at the end of a sequence.
///
/// A provider seam so the controller test can prove the step order without
/// depending on the banner widget.
typedef PendingSessionRefresh = void Function();

final Provider<PendingSessionRefresh> pendingSessionRefreshProvider =
    Provider<PendingSessionRefresh>((Ref ref) {
      return () => ref.invalidate(pendingSessionProvider);
    });

typedef _ActiveSessionWatch = ({
  Completer<void>? settled,
  ProviderSubscription<AsyncValue<Session?>>? subscription,
});

/// Runs the launch/resume sequence once per launch and resume (T-26).
///
/// Exact order (functional spec §8.3, D6):
/// 1. restore the active session silently (await the first load),
/// 2. auto-stop an expired RUNNING session, if the setting is on,
/// 3. re-evaluate the T-24 pending banner.
///
/// Each step is isolated: a failure is logged and the later steps still run,
/// and [state] always ends [LaunchSequenceStatus.done] (D11). Concurrent
/// triggers are serialized: at most one sequence runs and at most one more is
/// queued (D12).
class LaunchSequenceController extends Notifier<LaunchSequenceStatus> {
  Future<void>? _active;
  bool _queued = false;

  @override
  LaunchSequenceStatus build() => LaunchSequenceStatus.idle;

  /// Requests a sequence for [trigger], coalescing concurrent requests.
  ///
  /// The returned future completes when the whole drain (including a queued
  /// follow-up) is finished.
  Future<void> run(LaunchTrigger trigger) {
    _queued = true;
    final Future<void>? active = _active;
    if (active != null) return active;
    final Future<void> started = _drain();
    _active = started;
    return started;
  }

  Future<void> _drain() async {
    try {
      while (_queued) {
        _queued = false;
        await _runOnce();
      }
    } finally {
      _active = null;
    }
  }

  Future<void> _runOnce() async {
    state = LaunchSequenceStatus.running;
    try {
      final Session? restored = await _restore();
      await _autoStop(restored);
      _refreshPending();
    } finally {
      state = LaunchSequenceStatus.done;
    }
  }

  /// Step 1: await the first active-session load. Never shows UI.
  ///
  /// A plain `ref.read(activeSessionProvider.future)` is not enough in
  /// Riverpod 3: with no listener the provider is paused, so its future never
  /// resolves. The subscription also keeps the stream active until the first
  /// value arrives.
  Future<Session?> _restore() async {
    final Completer<Session?> loaded = Completer<Session?>();
    final ProviderSubscription<AsyncValue<Session?>> subscription = ref.listen(
      activeSessionProvider,
      (previous, next) {
        if (loaded.isCompleted) return;
        next.when(
          data: loaded.complete,
          loading: () {},
          error: loaded.completeError,
        );
      },
      fireImmediately: true,
    );
    try {
      return await loaded.future;
    } catch (error, stackTrace) {
      _log('restore', error, stackTrace);
      return null;
    } finally {
      subscription.close();
    }
  }

  /// Step 2: read `auto_stop_hours` fresh (D5) and auto-stop if it is on.
  Future<void> _autoStop(Session? restored) async {
    try {
      final AppSettings settings = await ref
          .read(settingsRepositoryProvider)
          .read();
      final int hours = settings.autoStopHours;
      if (hours <= 0) return;

      // Listen before the write, so the stale RUNNING snapshot cannot be
      // read by the pending banner after the state leaves `running`.
      final _ActiveSessionWatch watch = _watchActiveSession(restored);
      try {
        final AutoStopResult result = await ref
            .read(recoveryRepositoryProvider)
            .autoStopExpiredSession(autoStopHours: hours);
        if (result is AutoStopApplied &&
            restored != null &&
            result.sessionId == restored.id) {
          // Wait for the stream to stop reporting the completed session as
          // active (D6): a long-lived app would otherwise briefly show the
          // pending banner for a session auto-stop just finished.
          await watch.settled?.future;
        }
      } finally {
        watch.subscription?.close();
      }
    } catch (error, stackTrace) {
      _log('auto-stop', error, stackTrace);
    }
  }

  _ActiveSessionWatch _watchActiveSession(Session? restored) {
    if (restored == null || restored.status != SessionStatus.running) {
      return (settled: null, subscription: null);
    }
    final Completer<void> settled = Completer<void>();
    final ProviderSubscription<AsyncValue<Session?>> subscription = ref
        .listen(activeSessionProvider, (previous, next) {
          final Session? session = next.asData?.value;
          if (session == null ||
              session.id != restored.id ||
              session.status != SessionStatus.running) {
            if (!settled.isCompleted) settled.complete();
          }
        });
    return (settled: settled, subscription: subscription);
  }

  /// Step 3: let the T-24 banner re-evaluate against the settled session.
  void _refreshPending() {
    try {
      ref.read(pendingSessionRefreshProvider)();
    } catch (error, stackTrace) {
      _log('pending refresh', error, stackTrace);
    }
  }

  void _log(String step, Object error, StackTrace stackTrace) {
    ref.read(launchSequenceLoggerProvider)(
      'Launch sequence step "$step" failed: $error\n$stackTrace',
    );
  }
}

/// The single app-wide launch sequence controller.
final NotifierProvider<LaunchSequenceController, LaunchSequenceStatus>
launchSequenceControllerProvider =
    NotifierProvider<LaunchSequenceController, LaunchSequenceStatus>(
      LaunchSequenceController.new,
    );