import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/lifecycle/app_lifecycle_provider.dart';
import '../../../../core/time/clock.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../../timer/data/timer_providers.dart';
import '../../../timer/domain/session.dart';
import '../../../timer/presentation/timer_providers.dart';
import '../../domain/pending_session.dart';
import 'launch_sequence_controller.dart';

/// The pending session, reduced to what the banner needs (ticket T-24).
///
/// [startedAtMs] is the session's `started_at` (the first segment start),
/// used for the banner copy (D5). [sessionId] opens `/end-time/:sessionId`.
final class PendingSessionInfo {
  const PendingSessionInfo({
    required this.sessionId,
    required this.startedAtMs,
  });

  final String sessionId;
  final int startedAtMs;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PendingSessionInfo &&
          sessionId == other.sessionId &&
          startedAtMs == other.startedAtMs;

  @override
  int get hashCode => Object.hash(sessionId, startedAtMs);

  @override
  String toString() =>
      'PendingSessionInfo($sessionId, startedAt: $startedAtMs)';
}

/// A 60-second re-evaluation tick for [pendingSessionProvider] (D7).
///
/// Emits `clock.nowMs()` immediately on subscribe and then once every 60
/// seconds while something listens and the app is resumed. It is deliberately
/// independent of the one-second elapsed ticker: the banner only needs to
/// notice a threshold crossing, not to animate.
///
/// The periodic subscription is owned by a [StreamController] whose `onCancel`
/// cancels it, so the timer is released as soon as the provider is disposed.
/// Override this provider in tests with a controllable stream.
final pendingTickProvider = StreamProvider.autoDispose<int>((ref) {
  final Clock clock = ref.watch(clockProvider);
  final AppLifecycleState lifecycle = ref.watch(appLifecycleProvider);
  if (lifecycle != AppLifecycleState.resumed) {
    return Stream<int>.value(clock());
  }
  return _sixtySecondTicks(clock, ref);
});

Stream<int> _sixtySecondTicks(Clock clock, Ref ref) {
  late final StreamController<int> controller;
  StreamSubscription<int>? periodicSub;
  controller = StreamController<int>(
    onListen: () {
      controller.add(clock());
      periodicSub = Stream<int>.periodic(
        const Duration(seconds: 60),
        (_) => clock(),
      ).listen(controller.add, onError: controller.addError);
      ref.onDispose(() {
        periodicSub?.cancel();
      });
    },
    onCancel: () {
      periodicSub?.cancel();
    },
  );
  return controller.stream;
}

/// The active session when it is pending, otherwise null (ticket T-24, D7).
///
/// Re-evaluates when:
/// - the active session changes (start, pause, resume, stop, discard),
/// - the unfinished threshold setting changes,
/// - the app returns to `resumed`,
/// - [pendingTickProvider] emits (once a minute while something listens).
///
/// Reading a completed session, no session, or loading/error data gives null.
final pendingSessionProvider = Provider.autoDispose<PendingSessionInfo?>((ref) {
  final AsyncValue<Session?> sessionAsync = ref.watch(activeSessionProvider);
  final Session? session = sessionAsync.when(
    data: (Session? value) => value,
    loading: () => null,
    error: (_, __) => null,
  );
  if (session == null) return null;

  // While the launch/resume sequence runs, never show the banner: the active
  // session stream can still hold the RUNNING snapshot of a session that
  // auto-stop just completed (D6). `idle` (controller never started) keeps
  // the normal T-24 behavior.
  if (ref.watch(launchSequenceControllerProvider) ==
      LaunchSequenceStatus.running) {
    return null;
  }

  final int thresholdHours = ref.watch(unfinishedThresholdHoursProvider);
  final Clock clock = ref.watch(clockProvider);
  // Rebuild on every lifecycle change (notably `resumed`) even before the
  // tick stream emits again (D7).
  ref.watch(appLifecycleProvider);
  // The tick is a heartbeat, not the time source: every rebuild (session,
  // threshold, lifecycle or tick) must compare against the live clock, or a
  // threshold change could use a value up to 60 seconds stale.
  ref.watch(pendingTickProvider);
  final int nowMs = clock();

  if (!isPending(session, nowMs, thresholdHours)) return null;
  return PendingSessionInfo(
    sessionId: session.id,
    startedAtMs: session.startedAt,
  );
});
