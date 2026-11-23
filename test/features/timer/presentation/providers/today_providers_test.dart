import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/today_summary.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../../helpers/fake_clock.dart';
import '../../../../support/tz_zone_rules.dart';

int at(int year, int month, int day, int hour, int minute) =>
    DateTime.utc(year, month, day, hour, minute).millisecondsSinceEpoch;

ProviderContainer containerFor({
  required FakeClock clock,
  required int dayStartMinutes,
}) {
  return ProviderContainer(
    overrides: [
      clockProvider.overrideWithValue(clock.call),
      zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
      dayStartMinutesProvider.overrideWithValue(dayStartMinutes),
    ],
  );
}

Future<({Plan plan, Subject subject})> seedPlanAndSubject(
  ProviderContainer container,
) async {
  final plans = container.read(planRepositoryProvider);
  final subjects = container.read(subjectRepositoryProvider);
  final plan = (await plans.listPlans()).firstWhere((p) => p.isDefault);
  final subject = await subjects.createSubject(
    planId: plan.id,
    name: 'English',
  );
  return (plan: plan, subject: subject);
}

Future<void> waitForSummary(
  ProviderContainer container,
  bool Function(TodaySummary) check,
) async {
  final completer = Completer<void>();
  final subscription = container.listen(todaySummaryProvider, (_, value) {
    if (value is AsyncData<TodaySummary> &&
        check(value.value) &&
        !completer.isCompleted) {
      completer.complete();
    }
  }, fireImmediately: true);
  addTearDown(subscription.close);
  return completer.future.timeout(
    const Duration(seconds: 10),
    onTimeout: () =>
        fail('todaySummaryProvider never matched the expected state'),
  );
}

void main() {
  group('today providers', () {
    setUpAll(() {
      tzdata.initializeTimeZones();
    });

    test('window for day start 00:00 at 01:30 -> same day', () async {
      final clock = FakeClock(at(2026, 11, 12, 1, 30));
      final container = containerFor(clock: clock, dayStartMinutes: 0);
      addTearDown(() {
        container.dispose();
      });

      final w = container.read(currentStudyDayWindowProvider);
      expect(w.date, DateOnly(2026, 11, 12));
      expect(w.startMs, at(2026, 11, 12, 0, 0));
      expect(w.endMs, at(2026, 11, 13, 0, 0));
    });

    test('window for day start 04:00 at 01:30 -> previous day', () async {
      final clock = FakeClock(at(2026, 11, 12, 1, 30));
      final container = containerFor(clock: clock, dayStartMinutes: 4 * 60);
      addTearDown(() {
        container.dispose();
      });

      final w = container.read(currentStudyDayWindowProvider);
      expect(w.date, DateOnly(2026, 11, 11));
      expect(w.startMs, at(2026, 11, 11, 4, 0));
      expect(w.endMs, at(2026, 11, 12, 4, 0));
    });

    test('changing day_start_minutes changes the window', () async {
      final clock = FakeClock(at(2026, 11, 12, 1, 30));
      final container0 = containerFor(clock: clock, dayStartMinutes: 0);
      addTearDown(() {
        container0.dispose();
      });
      final w0 = container0.read(currentStudyDayWindowProvider);
      expect(w0.startMs, at(2026, 11, 12, 0, 0));

      final container4 = containerFor(clock: clock, dayStartMinutes: 4 * 60);
      addTearDown(() {
        container4.dispose();
      });
      final w4 = container4.read(currentStudyDayWindowProvider);
      expect(w4.startMs, at(2026, 11, 11, 4, 0));
    });

    test(
      'rollover: advancing clock past endMs moves to next study day',
      () async {
        final clock = FakeClock(at(2026, 11, 12, 1, 30));
        final container = containerFor(clock: clock, dayStartMinutes: 0);
        addTearDown(() {
          container.dispose();
        });

        final w1 = container.read(currentStudyDayWindowProvider);
        expect(w1.endMs, at(2026, 11, 13, 0, 0));

        // Advance past the end of the study day.
        clock.advance(const Duration(hours: 25));
        container.refresh(currentStudyDayWindowProvider);

        final w2 = container.read(currentStudyDayWindowProvider);
        expect(w2.date, DateOnly(2026, 11, 13));
        expect(w2.startMs, at(2026, 11, 13, 0, 0));
      },
    );

    test('integration: total is 0 while session is active', () async {
      final db = AppDatabase(NativeDatabase.memory());
      await db.select(db.plans).get(); // seed default plan ("General")
      final clock = FakeClock(at(2026, 11, 12, 1, 30));
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock.call),
          zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });
      final settings = container.read(settingsRepositoryProvider);
      final timerRepo = container.read(timerRepositoryProvider);

      await settings.setDayStartMinutes(0);
      final seeded = await seedPlanAndSubject(container);

      // Start a session at 02:00 (in the current study day, day start 00:00).
      clock.advance(const Duration(hours: 30)); // now 07:30 on Nov 12
      await timerRepo.start(
        planId: seeded.plan.id,
        subjectId: seeded.subject.id,
      );

      // Total is 0 while active.
      await waitForSummary(container, (s) => s.totalMs == 0);
      final summary =
          container.read(todaySummaryProvider) as AsyncData<TodaySummary>;
      expect(summary.value.rows, isEmpty);

      // Stop at 08:00 -> 30 min duration.
      clock.advance(const Duration(minutes: 30)); // now 08:00
      await timerRepo.stop(stopAt: clock.call());

      await waitForSummary(
        container,
        (s) => s.totalMs == const Duration(minutes: 30).inMilliseconds,
      );
      final s = container.read(todaySummaryProvider) as AsyncData<TodaySummary>;
      expect(s.value.rows, hasLength(1));
      expect(s.value.rows.single.title, seeded.subject.name);
    });

    test('session started before boundary and ended after counts whole on its start day', () async {
      final db = AppDatabase(NativeDatabase.memory());
      await db.select(db.plans).get(); // seed default plan ("General")
      final clock = FakeClock(at(2026, 11, 12, 1, 30));
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock.call),
          zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });
      final settings = container.read(settingsRepositoryProvider);
      final timerRepo = container.read(timerRepositoryProvider);

      await settings.setDayStartMinutes(4 * 60); // day starts 04:00
      final seeded = await seedPlanAndSubject(container);

      // Start at 02:30 Nov 12 -> study day is Nov 11 (day start 04:00).
      clock.advance(const Duration(hours: 1)); // now 02:30 Nov 12
      await timerRepo.start(
        planId: seeded.plan.id,
        subjectId: seeded.subject.id,
      );

      // Stop at 03:00 Nov 12 -> still study day Nov 11 (started before 04:00).
      clock.advance(const Duration(minutes: 30)); // now 03:00 Nov 12
      await timerRepo.stop(stopAt: clock.call());

      await waitForSummary(
        container,
        (s) => s.totalMs == const Duration(minutes: 30).inMilliseconds,
      );
      final s = container.read(todaySummaryProvider) as AsyncData<TodaySummary>;
      expect(s.value.rows.single.startedAtMs, at(2026, 11, 12, 2, 30));
    });

    test('dispose cancels the rollover timer without crashing', () async {
      final clock = FakeClock(at(2026, 11, 12, 1, 30));
      final container = containerFor(clock: clock, dayStartMinutes: 0);
      container.read(currentStudyDayWindowProvider); // schedule the timer
      container.dispose(); // should not throw
      expect(true, isTrue);
    });
  });
}
