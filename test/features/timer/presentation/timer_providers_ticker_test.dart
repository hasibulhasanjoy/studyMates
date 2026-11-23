// ignore_for_file: depend_on_referenced_packages
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/lifecycle/app_lifecycle_provider.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/session_timing.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';

import '../../../helpers/fake_clock.dart';

int utcMs(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 11, 10, hour, minute, second).millisecondsSinceEpoch;

int baseMs() => utcMs(8, 0);

Segment seg(String id, int start, int? end) =>
    Segment(id: id, startAt: start, endAt: end);

Session makeSession({
  required SessionStatus status,
  required int startedAt,
  required List<Segment> segments,
}) {
  return Session(
    id: 's1',
    planId: 'p1',
    subjectId: null,
    startedAt: startedAt,
    endedAt: null,
    status: status,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: 0,
    updatedAt: 0,
    segments: segments,
  );
}

Session runningSession({required int startedAt}) => makeSession(
  status: SessionStatus.running,
  startedAt: startedAt,
  segments: [seg('g1', startedAt, null)],
);

Session pausedSession({required int startedAt, required int pausedAt}) =>
    makeSession(
      status: SessionStatus.paused,
      startedAt: startedAt,
      segments: [seg('g1', startedAt, pausedAt)],
    );

/// Lifecycle notifier used in tests that does not touch [WidgetsBinding].
///
/// Reads the top-level [_simulatedLifecycle] on every [build] so tests can
/// change it and refresh the provider.
AppLifecycleState _simulatedLifecycle = AppLifecycleState.resumed;

class _FakeLifecycleNotifier extends AppLifecycleNotifier {
  @override
  AppLifecycleState build() => _simulatedLifecycle;
}

/// Fake [TimerRepository] whose [watchActiveSession] emits from a controller
/// the test pushes sessions through.
class FakeTimerRepository implements TimerRepository {
  FakeTimerRepository(this._controller);

  final StreamController<Session?> _controller;

  @override
  Stream<Session?> watchActiveSession() => _controller.stream;

  @override
  Future<Session> start({required String planId, String? subjectId}) =>
      throw UnimplementedError();

  @override
  Future<Session> pause() => throw UnimplementedError();

  @override
  Future<Session> resume() => throw UnimplementedError();

  @override
  Future<Session> stop({
    int? stopAtMs,
    int? stopAt,
    String? note,
    PlanSubjectSelection? selection,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> discard() => throw UnimplementedError();

  @override
  Future<List<Session>> completedSessionsStartedBetween(int fromMs, int toMs) =>
      throw UnimplementedError();

  @override
  Stream<List<Session>> watchCompletedSessionsStartedBetween(
    int fromMs,
    int toMs,
  ) => throw UnimplementedError();

  @override
  Stream<List<SubjectSelection>> watchRecentSelections({int limit = 30}) =>
      throw UnimplementedError();
}

ProviderContainer buildContainer({
  required FakeClock clock,
  required StreamController<Session?> sessionController,
}) {
  final fakeRepo = FakeTimerRepository(sessionController);
  return ProviderContainer(
    overrides: [
      appLifecycleProvider.overrideWith(() => _FakeLifecycleNotifier()),
      clockProvider.overrideWithValue(clock.call),
      timerRepositoryProvider.overrideWithValue(fakeRepo),
    ],
  );
}

void setLifecycle(AppLifecycleState state, ProviderContainer container) {
  _simulatedLifecycle = state;
  container.refresh(appLifecycleProvider);
}

/// Runs [body] synchronously under [fakeAsync], then cancels any pending
/// timers so a perpetual ticker (from [Stream.periodic]) does not keep the
/// zone alive. All body operations are synchronous (flushMicrotasks, elapse,
/// provider reads), so no async/await is needed inside.
void _fakeAsync(void Function(FakeAsync async) body) {
  fakeAsync((async) {
    body(async);
    for (final timer in async.pendingTimers) {
      timer.cancel();
    }
  });
}

void main() {
  // Keep the global simulated lifecycle from leaking between tests that
  // change it (the fake notifier rebuilds from it).
  setUp(() => _simulatedLifecycle = AppLifecycleState.resumed);

  group('tickProvider (fake time)', () {
    test('emits immediately on subscribe, then once per second', () {
      _fakeAsync((async) {
        final clock = FakeClock(utcMs(8, 0));
        final controller = StreamController<Session?>();
        final container = buildContainer(
          clock: clock,
          sessionController: controller,
        );

        final values = <int>[];
        final sub = container.listen(tickProvider, (_, asyncValue) {
          asyncValue.when(
            data: (v) => values.add(v),
            loading: () {},
            error: (_, __) {},
          );
        });

        async.flushMicrotasks();
        expect(values, [baseMs()]);
        expect(async.pendingTimers, isNotEmpty);

        // Advance the clock and fake time in lock-step, one second at a time.
        clock.advance(const Duration(seconds: 1));
        async.elapse(const Duration(seconds: 1));
        async.flushMicrotasks();
        expect(values, [baseMs(), baseMs() + 1000]);

        clock.advance(const Duration(seconds: 1));
        async.elapse(const Duration(seconds: 1));
        async.flushMicrotasks();
        expect(values, [baseMs(), baseMs() + 1000, baseMs() + 2000]);

        clock.advance(const Duration(seconds: 1));
        async.elapse(const Duration(seconds: 1));
        async.flushMicrotasks();
        expect(values, [
          baseMs(),
          baseMs() + 1000,
          baseMs() + 2000,
          baseMs() + 3000,
        ]);

        sub.close();
        controller.close();
        container.dispose();
        async.flushMicrotasks();
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('each tick is a fresh clock read, not a counter', () {
      _fakeAsync((async) {
        final clock = FakeClock(utcMs(8, 0));
        final controller = StreamController<Session?>();
        final container = buildContainer(
          clock: clock,
          sessionController: controller,
        );

        final values = <int>[];
        final sub = container.listen(tickProvider, (_, asyncValue) {
          asyncValue.when(
            data: (v) => values.add(v),
            loading: () {},
            error: (_, __) {},
          );
        });
        async.flushMicrotasks();
        expect(values, [baseMs()]);

        // One tick elapses, but the wall clock jumps five minutes. The tick
        // must report the clock, never an increment of the previous value.
        clock.advance(const Duration(minutes: 5));
        async.elapse(const Duration(seconds: 1));
        async.flushMicrotasks();
        expect(values, [
          baseMs(),
          baseMs() + const Duration(minutes: 5).inMilliseconds,
        ]);

        sub.close();
        controller.close();
        container.dispose();
        async.flushMicrotasks();
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('no timer remains after the last listener is closed', () {
      _fakeAsync((async) {
        final clock = FakeClock(utcMs(8, 0));
        final controller = StreamController<Session?>();
        final container = buildContainer(
          clock: clock,
          sessionController: controller,
        );

        final sub = container.listen(tickProvider, (_, asyncValue) {
          asyncValue.when(data: (v) {}, loading: () {}, error: (_, __) {});
        });
        async.flushMicrotasks();
        expect(async.pendingTimers, isNotEmpty);

        sub.close();
        controller.close();
        container.dispose();
        async.flushMicrotasks();
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('no periodic timer while paused; restarts immediately on resume', () {
      _fakeAsync((async) {
        final clock = FakeClock(utcMs(8, 0));
        final controller = StreamController<Session?>();
        final container = buildContainer(
          clock: clock,
          sessionController: controller,
        );

        final values = <int>[];
        container.listen(tickProvider, (_, asyncValue) {
          asyncValue.when(
            data: (v) => values.add(v),
            loading: () {},
            error: (_, __) {},
          );
        });
        async.flushMicrotasks();
        expect(values, [baseMs()]);
        expect(async.pendingTimers, isNotEmpty);

        setLifecycle(AppLifecycleState.paused, container);
        async.elapse(Duration.zero);
        // The provider rebuilds into a one-shot Stream.value, so the old
        // periodic subscription is gone and no new ticks arrive while
        // paused. Stream.value adds one immediate emission with the current
        // clock value.
        expect(values.length, 2); // initial + Stream.value emission
        final valuesBeforePause = values.length;

        clock.advance(const Duration(seconds: 3));
        async.elapse(const Duration(seconds: 3));
        async.flushMicrotasks();
        // No new ticks arrive while paused (Stream.value already completed).
        expect(values.length, valuesBeforePause);

        setLifecycle(AppLifecycleState.resumed, container);
        async.elapse(Duration.zero);
        // The stream is recreated and emits immediately with the current clock.
        expect(values.last, baseMs() + 3000);

        // ...and the one-second ticker keeps running after the restart.
        clock.advance(const Duration(seconds: 1));
        async.elapse(const Duration(seconds: 1));
        async.flushMicrotasks();
        expect(values.last, baseMs() + 4000);

        clock.advance(const Duration(seconds: 1));
        async.elapse(const Duration(seconds: 1));
        async.flushMicrotasks();
        expect(values.last, baseMs() + 5000);

        container.dispose();
        controller.close();
      });
    });
  });

  group('elapsedProvider (fake time)', () {
    test('restores a running session from stored segments after app kill', () {
      _fakeAsync((async) {
        final clock = FakeClock(utcMs(8, 30));
        final controller = StreamController<Session?>();
        final container = buildContainer(
          clock: clock,
          sessionController: controller,
        );
        final sub = container.listen(elapsedProvider, (_, __) {});

        // The active session was started 30 minutes before launch and the
        // repository replays it. Elapsed comes from timestamps, not a
        // counter that would have reset when the app was killed.
        controller.add(runningSession(startedAt: utcMs(8, 0)));
        async.flushMicrotasks();
        expect(sub.read(), const Duration(minutes: 30));

        sub.close();
        container.dispose();
        controller.close();
      });
    });

    test(
      'RUNNING increases 1s per second and matches computeSessionTiming',
      () {
        _fakeAsync((async) {
          final clock = FakeClock(utcMs(8, 0));
          final controller = StreamController<Session?>();
          final session = runningSession(startedAt: utcMs(8, 0));
          final container = buildContainer(
            clock: clock,
            sessionController: controller,
          );
          final sub = container.listen(elapsedProvider, (_, __) {});

          // While the active session is still loading there is no timing.
          expect(container.read(activeSessionProvider).isLoading, isTrue);
          expect(container.read(sessionTimingProvider), isNull);

          controller.add(session);
          async.flushMicrotasks();
          expect(sub.read(), Duration.zero);

          clock.advance(const Duration(seconds: 1));
          async.elapse(const Duration(seconds: 1));
          async.flushMicrotasks();
          expect(sub.read(), const Duration(seconds: 1));

          clock.advance(const Duration(seconds: 1));
          async.elapse(const Duration(seconds: 1));
          async.flushMicrotasks();
          expect(sub.read(), const Duration(seconds: 2));

          // The last elapsed value must match computeSessionTiming.
          final timing = computeSessionTiming(
            session: session,
            nowMs: clock.now,
          );
          expect(sub.read(), timing.elapsed);

          sub.close();
          container.dispose();
          controller.close();
        });
      },
    );

    test(
      'RUNNING while backgrounded: ticker stops, elapsed catches up on resume',
      () {
        _fakeAsync((async) {
          final clock = FakeClock(utcMs(8, 0));
          final controller = StreamController<Session?>();
          final container = buildContainer(
            clock: clock,
            sessionController: controller,
          );
          final sub = container.listen(elapsedProvider, (_, __) {});

          controller.add(runningSession(startedAt: utcMs(8, 0)));
          async.flushMicrotasks();
          async.elapse(Duration.zero); // settle the select() scheduler task
          expect(sub.read(), Duration.zero);

          clock.advance(const Duration(seconds: 1));
          async.elapse(const Duration(seconds: 1));
          async.flushMicrotasks();
          expect(sub.read(), const Duration(seconds: 1));

          // Background the app: the ticker must stop (battery rule).
          setLifecycle(AppLifecycleState.paused, container);
          async.elapse(Duration.zero);
          clock.advance(const Duration(minutes: 10));
          async.elapse(const Duration(minutes: 10));
          async.flushMicrotasks();
          expect(sub.read(), const Duration(seconds: 1));
          expect(
            async.pendingTimers.where((timer) => timer.isPeriodic),
            isEmpty,
          );

          // Resume recomputes from the stored open segment, so the 10 minutes
          // spent in the background are included (FR-TMR-3).
          setLifecycle(AppLifecycleState.resumed, container);
          async.elapse(Duration.zero);
          async.flushMicrotasks();
          expect(sub.read(), const Duration(minutes: 10, seconds: 1));
          expect(
            async.pendingTimers.where((timer) => timer.isPeriodic),
            isNotEmpty,
          );

          sub.close();
          container.dispose();
          controller.close();
        });
      },
    );

    test('PAUSED: no ticker subscribed and elapsed stays frozen', () {
      _fakeAsync((async) {
        final clock = FakeClock(utcMs(8, 0));
        final controller = StreamController<Session?>();
        final session = pausedSession(
          startedAt: utcMs(8, 0),
          pausedAt: utcMs(8, 40),
        );
        final container = buildContainer(
          clock: clock,
          sessionController: controller,
        );
        final sub = container.listen(elapsedProvider, (_, __) {});

        controller.add(session);
        async.flushMicrotasks();
        // Riverpod 3.x schedules the select() dependent rebuild on a
        // zero-duration timer; run it so only real tickers are measured.
        async.elapse(Duration.zero);
        expect(sub.read(), const Duration(minutes: 40));
        expect(async.pendingTimers, isEmpty);

        clock.advance(const Duration(minutes: 10));
        async.elapse(const Duration(minutes: 10));
        async.flushMicrotasks();
        expect(sub.read(), const Duration(minutes: 40));
        expect(async.pendingTimers, isEmpty);

        sub.close();
        container.dispose();
        controller.close();
      });
    });

    test(
      'RUNNING -> PAUSED -> RUNNING: freezes during pause, continues after',
      () {
        _fakeAsync((async) {
          final clock = FakeClock(utcMs(8, 0));
          final controller = StreamController<Session?>();
          final container = buildContainer(
            clock: clock,
            sessionController: controller,
          );
          final elapsedSub = container.listen(elapsedProvider, (_, __) {});
          final pausedSub = container.listen(pausedTotalProvider, (_, __) {});

          final running = runningSession(startedAt: utcMs(8, 0));
          controller.add(running);
          async.flushMicrotasks();
          expect(elapsedSub.read(), Duration.zero);

          clock.advance(const Duration(minutes: 10));
          async.elapse(const Duration(minutes: 10));
          async.flushMicrotasks();
          expect(elapsedSub.read(), const Duration(minutes: 10));

          // pause at 8:10 -> closed segment 8:00-8:10, ticker stops
          clock.now = utcMs(8, 10);
          final paused = pausedSession(
            startedAt: utcMs(8, 0),
            pausedAt: utcMs(8, 10),
          );
          controller.add(paused);
          async.flushMicrotasks();
          async.elapse(Duration.zero); // let the autoDispose ticker tear down
          expect(elapsedSub.read(), const Duration(minutes: 10));
          expect(pausedSub.read(), Duration.zero);
          expect(
            async.pendingTimers.where((timer) => timer.isPeriodic),
            isEmpty,
          );

          // time passes while paused -> elapsed frozen (no ticker subscribed)
          clock.advance(const Duration(minutes: 5));
          async.elapse(const Duration(minutes: 5));
          async.flushMicrotasks();
          expect(elapsedSub.read(), const Duration(minutes: 10));

          // resume at 8:15 -> new open segment at 8:15, elapsed continues
          clock.now = utcMs(8, 15);
          final resumed = makeSession(
            status: SessionStatus.running,
            startedAt: utcMs(8, 0),
            segments: [
              seg('g1', utcMs(8, 0), utcMs(8, 10)),
              seg('g2', utcMs(8, 15), null),
            ],
          );
          controller.add(resumed);
          async.flushMicrotasks();
          expect(elapsedSub.read(), const Duration(minutes: 10));
          expect(pausedSub.read(), const Duration(minutes: 5));
          expect(
            async.pendingTimers.where((timer) => timer.isPeriodic),
            isNotEmpty,
          );

          clock.advance(const Duration(minutes: 5));
          async.elapse(const Duration(minutes: 5));
          async.flushMicrotasks();
          expect(elapsedSub.read(), const Duration(minutes: 15));

          elapsedSub.close();
          pausedSub.close();
          container.dispose();
          controller.close();
        });
      },
    );

    test('no session: elapsed zero, timing null, no timer pending', () {
      _fakeAsync((async) {
        final clock = FakeClock(utcMs(8, 0));
        final controller = StreamController<Session?>();
        final container = buildContainer(
          clock: clock,
          sessionController: controller,
        );
        final elapsedSub = container.listen(elapsedProvider, (_, __) {});
        final pausedSub = container.listen(pausedTotalProvider, (_, __) {});
        final timingSub = container.listen(sessionTimingProvider, (_, __) {});

        controller.add(null);
        async.flushMicrotasks();
        // Riverpod 3.x schedules the select() dependent rebuild on a
        // zero-duration timer; run it so only real tickers are measured.
        async.elapse(Duration.zero);
        expect(container.read(activeSessionProvider).hasValue, isTrue);
        expect(container.read(activeSessionProvider).value, isNull);
        expect(elapsedSub.read(), Duration.zero);
        expect(pausedSub.read(), Duration.zero);
        expect(timingSub.read(), isNull);
        expect(async.pendingTimers, isEmpty);

        clock.advance(const Duration(minutes: 5));
        async.elapse(const Duration(minutes: 5));
        async.flushMicrotasks();
        expect(elapsedSub.read(), Duration.zero);
        expect(pausedSub.read(), Duration.zero);
        expect(timingSub.read(), isNull);
        expect(async.pendingTimers, isEmpty);

        elapsedSub.close();
        pausedSub.close();
        timingSub.close();
        container.dispose();
        controller.close();
      });
    });
  });
}
