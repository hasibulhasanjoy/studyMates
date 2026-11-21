import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/lifecycle/app_lifecycle_provider.dart';
import '../../../core/time/clock.dart';
import '../data/timer_providers.dart';
import '../domain/session.dart';
import '../domain/session_timing.dart';

/// Stream of the single active (RUNNING or PAUSED) [Session] with its
/// segments, or `null` when there is no active session.
///
/// Not `autoDispose`: it is warmed at app start so the active session is
/// restored silently on launch (functional spec §8.3). Use the `AsyncValue`
/// to tell loading (`awaiting`), no session (`data: null`) and an active
/// session (`data: Session`) apart.
///
/// Derived from the database, so it stays correct after the app is killed.
final activeSessionProvider = StreamProvider<Session?>((ref) {
  final repo = ref.watch(timerRepositoryProvider);
  return repo.watchActiveSession();
});

/// One-second ticker that only runs while something listens (`autoDispose`)
/// and while the app is in [AppLifecycleState.resumed].
///
/// Emits `clock.nowMs()` immediately on subscribe, then re-reads the clock
/// once per second. Never counts ticks — every emission is a fresh read, so
/// the display stays correct after a kill/restart.
///
/// When the app is not resumed (backgrounded) it emits the current time once
/// and starts no periodic timer (FR-TMR-9, battery rule). When the app
/// becomes resumed again the stream is recreated and emits immediately.
///
/// The periodic subscription is owned by a [StreamController] whose `onCancel`
/// cancels it, so the underlying timer is released as soon as the provider is
/// disposed (Riverpod only pauses the subscription on `onCancel`, so without
/// this the timer would outlive the provider).
final tickProvider = StreamProvider.autoDispose<int>((ref) {
  final lifecycle = ref.watch(appLifecycleProvider);
  final clock = ref.watch(clockProvider);
  final now = clock();
  if (lifecycle != AppLifecycleState.resumed) {
    return Stream.value(now);
  }
  return _tickingStream(clock, ref);
});

Stream<int> _tickingStream(Clock clock, Ref ref) {
  late final StreamController<int> controller;
  StreamSubscription<int>? periodicSub;
  controller = StreamController<int>(
    onListen: () {
      controller.add(clock());
      periodicSub = Stream<int>.periodic(
        const Duration(seconds: 1),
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

/// The computed [SessionTiming] for the active session, or `null` when there
/// is none or while loading.
///
/// For a RUNNING session it watches [tickProvider] so the timing recomputes
/// every second. For a PAUSED session it does NOT subscribe to the ticker —
/// elapsed is frozen and no timer runs.
final sessionTimingProvider = Provider.autoDispose<SessionTiming?>((ref) {
  final clock = ref.watch(clockProvider);
  final sessionAsync = ref.watch(activeSessionProvider);
  final session = sessionAsync.when(
    data: (data) => data,
    loading: () => null,
    error: (_, __) => null,
  );
  if (session == null) return null;

  final int nowMs = switch (session.status) {
    SessionStatus.running =>
      ref
          .watch(tickProvider)
          .when(
            data: (value) => value,
            loading: () => clock(),
            error: (_, __) => clock(),
          ),
    SessionStatus.paused || SessionStatus.completed => clock(),
  };

  return computeSessionTiming(session: session, nowMs: nowMs);
});

/// Active (studied) elapsed time of the active session, or `Duration.zero`
/// when there is no active session.
///
/// Note: returning zero does not mean there is no session — use
/// [activeSessionProvider] and [sessionTimingProvider] to distinguish.
/// Uses `.select` so consumers rebuild only when this value changes.
final elapsedProvider = Provider.autoDispose<Duration>((ref) {
  final elapsed = ref.watch(
    sessionTimingProvider.select((SessionTiming? timing) => timing?.elapsed),
  );
  return elapsed ?? Duration.zero;
});

/// Total paused time of the active session, derived from the gaps between
/// consecutive segments (never stored), or `Duration.zero` when there is no
/// active session.
///
/// Uses `.select` so consumers rebuild only when this value changes.
final pausedTotalProvider = Provider.autoDispose<Duration>((ref) {
  final pausedTotal = ref.watch(
    sessionTimingProvider.select(
      (SessionTiming? timing) => timing?.pausedTotal,
    ),
  );
  return pausedTotal ?? Duration.zero;
});
