// ignore_for_file: depend_on_referenced_packages
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/lifecycle/app_lifecycle_provider.dart';
import 'package:studymates/features/recovery/presentation/providers/launch_sequence_controller.dart';
import 'package:studymates/features/recovery/presentation/providers/pending_session_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';

import '../../../../helpers/fake_clock.dart';

const int _hour = 3600000;

Segment _seg(String id, int startAt, int? endAt) =>
    Segment(id: id, startAt: startAt, endAt: endAt);

Session _session({
  required SessionStatus status,
  required List<Segment> segments,
  int startedAt = 0,
}) {
  return Session(
    id: 's1',
    planId: 'p1',
    subjectId: null,
    startedAt: startedAt,
    endedAt: status == SessionStatus.completed ? segments.last.endAt : null,
    status: status,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: 0,
    updatedAt: 0,
    segments: segments,
  );
}

Session _runningFrom(int startAt) => _session(
  status: SessionStatus.running,
  segments: <Segment>[_seg('g1', startAt, null)],
);

Session _pausedAt(int startAt, int pausedAt) => _session(
  status: SessionStatus.paused,
  segments: <Segment>[_seg('g1', startAt, pausedAt)],
);

/// Mutable threshold used to prove that a settings change re-evaluates.
final class _ThresholdNotifier extends Notifier<int> {
  @override
  int build() => 8;

  void set(int value) => state = value;
}

final NotifierProvider<_ThresholdNotifier, int> _thresholdProvider =
    NotifierProvider<_ThresholdNotifier, int>(_ThresholdNotifier.new);

/// Lifecycle state shared with [_FakeLifecycleNotifier]; refresh the provider
/// after changing it, exactly like the ticker tests do.
AppLifecycleState _simulatedLifecycle = AppLifecycleState.resumed;

final class _FakeLifecycleNotifier extends AppLifecycleNotifier {
  @override
  AppLifecycleState build() => _simulatedLifecycle;
}

/// Pins the launch sequence to one status, without running it.
final class _FixedLaunchSequenceController extends LaunchSequenceController {
  _FixedLaunchSequenceController(this._status);

  final LaunchSequenceStatus _status;

  @override
  LaunchSequenceStatus build() => _status;
}

ProviderContainer _buildContainer({
  required FakeClock clock,
  required StreamController<Session?> sessions,
  required StreamController<int> ticks,
  LaunchSequenceStatus? launchStatus,
}) {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      if (launchStatus != null)
        launchSequenceControllerProvider.overrideWith(
          () => _FixedLaunchSequenceController(launchStatus),
        ),
      appLifecycleProvider.overrideWith(() => _FakeLifecycleNotifier()),
      clockProvider.overrideWithValue(clock.call),
      activeSessionProvider.overrideWith((Ref ref) => sessions.stream),
      pendingTickProvider.overrideWith((Ref ref) => ticks.stream),
      unfinishedThresholdHoursProvider.overrideWith(
        (Ref ref) => ref.watch(_thresholdProvider),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  setUp(() {
    _simulatedLifecycle = AppLifecycleState.resumed;
  });

  test('no active session gives null', () {
    final clock = FakeClock(0);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    sessions.add(null);
    expect(container.read(pendingSessionProvider), isNull);

    sub.close();
  });

  test('a fresh RUNNING session is null until the tick passes the threshold',
      () {
    final clock = FakeClock(0);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    sessions.add(_runningFrom(0));
    expect(container.read(pendingSessionProvider), isNull);

    clock.advance(const Duration(hours: 9));
    ticks.add(clock.now);

    expect(
      container.read(pendingSessionProvider),
      const PendingSessionInfo(sessionId: 's1', startedAtMs: 0),
    );

    sub.close();
  });

  test('a PAUSED session past the threshold gives its id and started_at', () {
    final clock = FakeClock(9 * _hour);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    sessions.add(_pausedAt(0, 0));
    expect(
      container.read(pendingSessionProvider),
      const PendingSessionInfo(sessionId: 's1', startedAtMs: 0),
    );

    sub.close();
  });

  test('resuming at the last moment resets the reference to the open start',
      () {
    final clock = FakeClock(9 * _hour);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    sessions.add(_pausedAt(0, 0));
    expect(container.read(pendingSessionProvider), isNotNull);

    sessions.add(
      _session(
        status: SessionStatus.running,
        segments: <Segment>[_seg('g1', 0, 0), _seg('g2', 9 * _hour, null)],
      ),
    );
    expect(container.read(pendingSessionProvider), isNull);

    sub.close();
  });

  test('a threshold change flips the result both ways', () {
    final clock = FakeClock(9 * _hour);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    sessions.add(_runningFrom(0));
    expect(container.read(pendingSessionProvider), isNotNull);

    container.read(_thresholdProvider.notifier).set(12);
    expect(container.read(pendingSessionProvider), isNull);

    container.read(_thresholdProvider.notifier).set(8);
    expect(container.read(pendingSessionProvider), isNotNull);

    sub.close();
  });

  test('resuming the app re-evaluates with an advanced clock, without a tick',
      () {
    final clock = FakeClock(8 * _hour);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    sessions.add(_runningFrom(0));
    ticks.add(clock.now);
    expect(container.read(pendingSessionProvider), isNull);

    _simulatedLifecycle = AppLifecycleState.paused;
    container.refresh(appLifecycleProvider);
    expect(container.read(pendingSessionProvider), isNull);

    clock.advance(const Duration(hours: 1));
    _simulatedLifecycle = AppLifecycleState.resumed;
    container.refresh(appLifecycleProvider);

    expect(container.read(pendingSessionProvider), isNotNull);

    sub.close();
  });

  test('a threshold change compares against the live clock, not the last tick',
      () {
    final clock = FakeClock(0);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    container.read(_thresholdProvider.notifier).set(12);
    sessions.add(_runningFrom(0));
    ticks.add(0);
    expect(container.read(pendingSessionProvider), isNull);

    clock.advance(const Duration(hours: 9));
    container.read(_thresholdProvider.notifier).set(8);

    expect(container.read(pendingSessionProvider), isNotNull);

    sub.close();
  });

  test('completing or discarding the session gives null', () {
    final clock = FakeClock(9 * _hour);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    sessions.add(_runningFrom(0));
    expect(container.read(pendingSessionProvider), isNotNull);

    sessions.add(null);
    expect(container.read(pendingSessionProvider), isNull);

    sub.close();
  });

  test('a running launch sequence suppresses the banner (D6)', () {
    final clock = FakeClock(9 * _hour);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
      launchStatus: LaunchSequenceStatus.running,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    sessions.add(_runningFrom(0));
    expect(container.read(pendingSessionProvider), isNull);

    sub.close();
  });

  test('the banner returns once the sequence is done (D6)', () {
    final clock = FakeClock(9 * _hour);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
      launchStatus: LaunchSequenceStatus.done,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    sessions.add(_runningFrom(0));
    expect(
      container.read(pendingSessionProvider),
      const PendingSessionInfo(sessionId: 's1', startedAtMs: 0),
    );

    sub.close();
  });

  test('idle keeps the normal T-24 banner', () {
    final clock = FakeClock(9 * _hour);
    final sessions = StreamController<Session?>(sync: true);
    final ticks = StreamController<int>(sync: true);
    final container = _buildContainer(
      clock: clock,
      sessions: sessions,
      ticks: ticks,
      launchStatus: LaunchSequenceStatus.idle,
    );
    final sub = container.listen(pendingSessionProvider, (_, __) {});

    sessions.add(_runningFrom(0));
    expect(container.read(pendingSessionProvider), isNotNull);

    sub.close();
  });

  test('disposing the last listener cancels the 60-second timer', () {
    fakeAsync((FakeAsync async) {
      final clock = FakeClock(1000);
      final container = ProviderContainer(
        overrides: [
          appLifecycleProvider.overrideWith(() => _FakeLifecycleNotifier()),
          clockProvider.overrideWithValue(clock.call),
        ],
      );

      container.listen(pendingTickProvider, (_, __) {});
      async.flushMicrotasks();
      expect(async.pendingTimers, isNotEmpty);

      container.dispose();
      async.flushMicrotasks();
      expect(async.pendingTimers, isEmpty);
    });
  });
}
