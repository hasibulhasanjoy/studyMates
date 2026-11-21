// ignore_for_file: depend_on_referenced_packages

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart'
    as timer_data;
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart'
    as timer_pres;

import '../../../helpers/fake_clock.dart';

int utcMs(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 11, 10, hour, minute, second).millisecondsSinceEpoch;

Future<String> generalPlanId(AppDatabase db) async {
  final row = await (db.select(
    db.plans,
  )..where((p) => p.isDefault.equals(true))).getSingle();
  return row.id;
}

Future<void> seedSubject(
  AppDatabase db, {
  required String id,
  required String planId,
  required String name,
}) async {
  await db
      .into(db.subjects)
      .insert(
        SubjectsCompanion.insert(
          id: id,
          planId: planId,
          name: name,
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

ProviderContainer buildTimerContainer({
  required AppDatabase db,
  required SettingsRepository settings,
  required FakeClock clock,
}) {
  return ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      settingsRepositoryProvider.overrideWithValue(settings),
      timer_data.clockProvider.overrideWithValue(clock.call),
    ],
  );
}

/// Advance the fake clock and wait long enough for the real one-second ticker
/// (kept alive by the `elapsedProvider` listener below) to re-emit the new
/// clock value, then settle the event queue.
Future<void> advanceAndTick(FakeClock clock, Duration d) async {
  clock.advance(d);
  await Future<void>.delayed(const Duration(seconds: 2));
  await pumpEventQueue();
}

void main() {
  group('timer providers (real Drift, fake clock)', () {
    late AppDatabase db;
    late SettingsRepository settings;
    late FakeClock clock;
    late TimerRepository repo;
    late String planId;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.customStatement('PRAGMA foreign_keys = ON');
      settings = SettingsRepositoryImpl(db);
      clock = FakeClock(utcMs(7, 0));
      planId = await generalPlanId(db);
      await seedSubject(db, id: 'sub-1', planId: planId, name: 'English');
      container = buildTimerContainer(db: db, settings: settings, clock: clock);
      repo = container.read(timer_data.timerRepositoryProvider);
      addTearDown(() async {
        container.dispose();
        await db.close();
      });
    });

    test('empty database: activeSessionProvider yields null and derived values are zero', () async {
      final emissions = <Session?>[];
      Duration? capturedElapsed;
      container.listen(
        timer_pres.activeSessionProvider,
        (_, async) => emissions.add(async.value),
      );
      container.listen(
        timer_pres.elapsedProvider,
        (_, v) => capturedElapsed = v,
      );
      await pumpEventQueue();
      capturedElapsed = container.read(timer_pres.elapsedProvider);

      expect(emissions.last, isNull);
      expect(capturedElapsed, Duration.zero);
      expect(container.read(timer_pres.pausedTotalProvider), Duration.zero);
      expect(container.read(timer_pres.sessionTimingProvider), isNull);
    });

    test('start yields a RUNNING session; elapsed is 0 then advances with the clock', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final emissions = <Session?>[];
      Duration? capturedElapsed;
      container.listen(
        timer_pres.activeSessionProvider,
        (_, async) => emissions.add(async.value),
      );
      container.listen(
        timer_pres.elapsedProvider,
        (_, v) => capturedElapsed = v,
      );
      await pumpEventQueue();

      clock.now = utcMs(8, 0);
      await repo.start(planId: planId, subjectId: 'sub-1');
      await pumpEventQueue();
      capturedElapsed = container.read(timer_pres.elapsedProvider);

      final active = emissions.last;
      expect(active, isNotNull);
      expect(active!.status, SessionStatus.running);
      expect(active.segments, hasLength(1));
      expect(active.segments.single.endAt, isNull);

      expect(capturedElapsed, Duration.zero);

      await advanceAndTick(clock, const Duration(minutes: 10));
      expect(capturedElapsed, const Duration(minutes: 10));
    });

    test('pause freezes elapsed; resume continues', () async {
      Duration? capturedElapsed;
      container.listen(
        timer_pres.elapsedProvider,
        (_, v) => capturedElapsed = v,
      );
      await pumpEventQueue();

      clock.now = utcMs(8, 0);
      await repo.start(planId: planId, subjectId: 'sub-1');
      await pumpEventQueue();
      capturedElapsed = container.read(timer_pres.elapsedProvider);

      clock.now = utcMs(8, 10);
      await repo.pause();
      await pumpEventQueue();
      capturedElapsed = container.read(timer_pres.elapsedProvider);

      expect(capturedElapsed, const Duration(minutes: 10));
      expect(container.read(timer_pres.pausedTotalProvider), Duration.zero);

      // Time passes while paused: elapsed stays frozen (no ticker subscribed).
      clock.now = utcMs(8, 20);
      await pumpEventQueue();
      expect(capturedElapsed, const Duration(minutes: 10));

      clock.now = utcMs(8, 15);
      await repo.resume();
      await pumpEventQueue();
      capturedElapsed = container.read(timer_pres.elapsedProvider);

      expect(capturedElapsed, const Duration(minutes: 10));
      await advanceAndTick(clock, const Duration(minutes: 5));
      expect(capturedElapsed, const Duration(minutes: 15));
      expect(
        container.read(timer_pres.pausedTotalProvider),
        const Duration(minutes: 5),
      );
    });

    test(
      'stop completes the session and the provider yields null again',
      () async {
        final emissions = <Session?>[];
        container.listen(
          timer_pres.activeSessionProvider,
          (_, async) => emissions.add(async.value),
        );
        await pumpEventQueue();

        clock.now = utcMs(8, 0);
        await repo.start(planId: planId, subjectId: 'sub-1');
        await pumpEventQueue();

        clock.now = utcMs(8, 40);
        await repo.stop(stopAt: utcMs(8, 40));
        await pumpEventQueue();

        expect(emissions.last, isNull);
        expect(container.read(timer_pres.elapsedProvider), Duration.zero);
        expect(container.read(timer_pres.sessionTimingProvider), isNull);
      },
    );

    test(
      'discard deletes the active session and the provider yields null',
      () async {
        final emissions = <Session?>[];
        container.listen(
          timer_pres.activeSessionProvider,
          (_, async) => emissions.add(async.value),
        );
        await pumpEventQueue();

        clock.now = utcMs(8, 0);
        await repo.start(planId: planId, subjectId: 'sub-1');
        await pumpEventQueue();

        await repo.discard();
        await pumpEventQueue();

        expect(emissions.last, isNull);
        expect(container.read(timer_pres.elapsedProvider), Duration.zero);
        expect(container.read(timer_pres.pausedTotalProvider), Duration.zero);
      },
    );

    test('restart simulation: new container on the same db restores elapsed and pausedTotal', () async {
      final emissions = <Session?>[];
      container.listen(
        timer_pres.activeSessionProvider,
        (_, async) => emissions.add(async.value),
      );
      await pumpEventQueue();

      final t0 = utcMs(8, 0);
      clock.now = t0;
      await repo.start(planId: planId, subjectId: 'sub-1');
      await pumpEventQueue();

      clock.now = utcMs(8, 10);
      await repo.pause();
      await pumpEventQueue();

      clock.now = utcMs(8, 15);
      await repo.resume();
      await pumpEventQueue();

      expect(
        container.read(timer_pres.elapsedProvider),
        const Duration(minutes: 10),
      );
      expect(
        container.read(timer_pres.pausedTotalProvider),
        const Duration(minutes: 5),
      );

      // Simulate app kill: dispose the first container, keep the database alive.
      container.dispose();

      // A fresh container on the same in-memory database, clock 30 min after start.
      clock.now = utcMs(8, 30);
      final container2 = buildTimerContainer(
        db: db,
        settings: settings,
        clock: clock,
      );
      addTearDown(() async {
        container2.dispose();
      });

      final emissions2 = <Session?>[];
      container2.listen(
        timer_pres.activeSessionProvider,
        (_, async) => emissions2.add(async.value),
      );
      await pumpEventQueue();

      final active2 = emissions2.last;
      expect(active2, isNotNull);
      expect(active2!.status, SessionStatus.running);
      expect(active2.segments, hasLength(2));
      expect(active2.segments[0].startAt, t0);
      expect(active2.segments[0].endAt, utcMs(8, 10));
      expect(active2.segments[1].startAt, utcMs(8, 15));
      expect(active2.segments[1].endAt, isNull);

      // closed segment 8:00-8:10 (10m) + open segment 8:15->8:30 (15m) = 25m
      expect(
        container2.read(timer_pres.elapsedProvider),
        const Duration(minutes: 25),
      );
      // gap 8:10->8:15 = 5m
      expect(
        container2.read(timer_pres.pausedTotalProvider),
        const Duration(minutes: 5),
      );
      final timing2 = container2.read(timer_pres.sessionTimingProvider);
      expect(timing2, isNotNull);
      expect(timing2!.isRunning, isTrue);
      expect(timing2.startedAtMs, t0);

      container2.dispose();
    });

    test('session started far in the past is restored silently with correct elapsed', () async {
      final emissions = <Session?>[];
      container.listen(
        timer_pres.activeSessionProvider,
        (_, async) => emissions.add(async.value),
      );
      await pumpEventQueue();

      final startedAt = utcMs(8, 0) - const Duration(hours: 20).inMilliseconds;
      clock.now = startedAt;
      await repo.start(planId: planId, subjectId: 'sub-1');
      await pumpEventQueue();

      // Advance the clock 20 hours without touching the session (launch later).
      clock.now = utcMs(8, 0);
      await pumpEventQueue();

      final active = emissions.last;
      expect(active, isNotNull);
      expect(active!.status, SessionStatus.running);
      expect(
        container.read(timer_pres.elapsedProvider),
        const Duration(hours: 20),
      );
      expect(container.read(timer_pres.pausedTotalProvider), Duration.zero);
    });
  });
}
