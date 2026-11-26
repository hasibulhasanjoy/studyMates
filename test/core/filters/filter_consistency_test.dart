@Timeout(Duration(seconds: 30))
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/features/dashboard/data/drift_stats_repository.dart';
import 'package:studymates/features/dashboard/domain/stats_calculator.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/logs/data/drift_log_repository.dart';
import 'package:studymates/features/logs/domain/log_repository.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';

import '../../support/filter_fixture.dart';
import '../../support/session_seed.dart';
import '../../support/tz_zone_rules.dart';

int _ms(DateTime value) => value.millisecondsSinceEpoch;

/// Seeds the S1-S8 story shared by the T-33 filter tests.
Future<void> _seedStory(AppDatabase db) async {
  await seedFilterFixture(db);

  Future<void> add(
    String id, {
    required String planId,
    String? subjectId,
    required DateTime start,
    DateTime? end,
    required List<(int, int?)> segments,
    dbconv.SessionStatus status = dbconv.SessionStatus.completed,
  }) {
    return seedSession(
      db,
      id: id,
      planId: planId,
      subjectId: subjectId,
      startedAt: _ms(start),
      endedAt: end == null ? null : _ms(end),
      status: status,
      segments: segments,
    );
  }

  // S1 Mon 08:00-09:10 BCS > English, 70m.
  final DateTime s1Start = fixtureAt(9, 8);
  final DateTime s1End = fixtureAt(9, 9, 10);
  await add(
    's1',
    planId: kBcsPlanId,
    subjectId: kBcsEnglishId,
    start: s1Start,
    end: s1End,
    segments: <(int, int?)>[(_ms(s1Start), _ms(s1End))],
  );

  // S2 Mon 10:00-11:30 BCS > Math, 90m.
  final DateTime s2Start = fixtureAt(9, 10);
  final DateTime s2End = fixtureAt(9, 11, 30);
  await add(
    's2',
    planId: kBcsPlanId,
    subjectId: kBcsMathId,
    start: s2Start,
    end: s2End,
    segments: <(int, int?)>[(_ms(s2Start), _ms(s2End))],
  );

  // S3 Mon 20:00-21:00 IELTS > English, 60m.
  final DateTime s3Start = fixtureAt(9, 20);
  final DateTime s3End = fixtureAt(9, 21);
  await add(
    's3',
    planId: kIeltsPlanId,
    subjectId: kIeltsEnglishId,
    start: s3Start,
    end: s3End,
    segments: <(int, int?)>[(_ms(s3Start), _ms(s3End))],
  );

  // S4 Tue 09:00-10:00 BCS without a subject, 60m.
  final DateTime s4Start = fixtureAt(10, 9);
  final DateTime s4End = fixtureAt(10, 10);
  await add(
    's4',
    planId: kBcsPlanId,
    start: s4Start,
    end: s4End,
    segments: <(int, int?)>[(_ms(s4Start), _ms(s4End))],
  );

  // S5 Tue 23:00-Wed 01:30 IELTS > English, 150m; belongs to Tuesday.
  final DateTime s5Start = fixtureAt(10, 23);
  final DateTime s5End = fixtureAt(11, 1, 30);
  await add(
    's5',
    planId: kIeltsPlanId,
    subjectId: kIeltsEnglishId,
    start: s5Start,
    end: s5End,
    segments: <(int, int?)>[(_ms(s5Start), _ms(s5End))],
  );

  // S6 Wed 08:00-08:40 and 09:10-10:00 BCS > English, 90m.
  final DateTime s6a = fixtureAt(11, 8);
  final DateTime s6b = fixtureAt(11, 8, 40);
  final DateTime s6c = fixtureAt(11, 9, 10);
  final DateTime s6d = fixtureAt(11, 10);
  await add(
    's6',
    planId: kBcsPlanId,
    subjectId: kBcsEnglishId,
    start: s6a,
    end: s6d,
    segments: <(int, int?)>[(_ms(s6a), _ms(s6b)), (_ms(s6c), _ms(s6d))],
  );

  // S7 Thu 07:00-08:00 archived Old, no subject, 60m.
  final DateTime s7Start = fixtureAt(12, 7);
  final DateTime s7End = fixtureAt(12, 8);
  await add(
    's7',
    planId: kOldPlanId,
    start: s7Start,
    end: s7End,
    segments: <(int, int?)>[(_ms(s7Start), _ms(s7End))],
  );

  // S8 Thu 12:00 still running BCS > English; Log only, never a total.
  final DateTime s8Start = fixtureAt(12, 12);
  await add(
    's8',
    planId: kBcsPlanId,
    subjectId: kBcsEnglishId,
    start: s8Start,
    segments: <(int, int?)>[(_ms(s8Start), null)],
    status: dbconv.SessionStatus.running,
  );
}

void main() {
  late ZoneRules utc;
  late AppDatabase db;
  late DriftLogRepository logRepository;
  late DriftStatsRepository statsRepository;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.select(db.plans).get(); // seeds General
    await _seedStory(db);
    logRepository = DriftLogRepository(db);
    statsRepository = DriftStatsRepository(db);
  });

  tearDown(() => db.close());

  StatsRangeWindow weekWindow() => StatsRangeResolver.resolve(
    kind: StatsRangeKind.week,
    selectedDate: const DateOnly(2026, 11, 12),
    dayStartMinutes: 0,
    zone: utc,
  );

  Future<List<LogSessionItem>> logItems(
    SessionCriteria criteria, {
    int limit = 100,
  }) async {
    final LogPage page = await logRepository
        .watchLogPage(limit: limit, criteria: criteria)
        .first;
    return page.items;
  }

  Future<StatsResult> statsFor(
    SessionCriteria criteria,
    StatsRangeWindow window, {
    required int dayStartMinutes,
  }) async {
    final List<StatsSession> sessions = await statsRepository
        .watchCompletedSessions(window, criteria: criteria)
        .first;
    return StatsCalculator.calculate(
      window: window,
      sessions: sessions,
      dayStartMinutes: dayStartMinutes,
      zone: utc,
    );
  }

  int logTotalOf(List<LogSessionItem> items) => items
      .where((LogSessionItem item) => item.countsTowardDayTotal)
      .fold<int>(
        0,
        (int sum, LogSessionItem item) =>
            sum + item.activeDuration.inMilliseconds,
      );

  group('T-33 filter consistency', () {
    test('unfiltered Log rows sum to the Stats Week total', () async {
      final List<LogSessionItem> items = await logItems(SessionCriteria.none);
      final StatsResult stats = await statsFor(
        SessionCriteria.none,
        weekWindow(),
        dayStartMinutes: 0,
      );

      expect(items, hasLength(8)); // S8 is still running and stays visible
      expect(
        items.where((LogSessionItem item) => item.countsTowardDayTotal),
        hasLength(7),
      );
      expect(logTotalOf(items), 580 * 60 * 1000);
      expect(stats.totalMs, 580 * 60 * 1000);
      expect(stats.sessionCount, 7);
      expect(logTotalOf(items), stats.totalMs);
    });

    test('every scope filter gives the same Log and Stats totals', () async {
      final List<({String name, SessionFilter filter, int minutes})> cases =
          <({String name, SessionFilter filter, int minutes})>[
            (
              name: 'none',
              filter: SessionFilter(),
              minutes: 580,
            ),
            (
              name: 'BCS',
              filter: SessionFilter(planId: kBcsPlanId),
              minutes: 310,
            ),
            (
              name: 'IELTS',
              filter: SessionFilter(planId: kIeltsPlanId),
              minutes: 210,
            ),
            (
              name: 'BCS > English',
              filter: SessionFilter(subjectId: kBcsEnglishId),
              minutes: 160,
            ),
            (
              name: 'IELTS > English',
              filter: SessionFilter(subjectId: kIeltsEnglishId),
              minutes: 210,
            ),
            (
              name: 'Old (archived)',
              filter: SessionFilter(planId: kOldPlanId),
              minutes: 60,
            ),
          ];

      for (final (:String name, :SessionFilter filter, :int minutes)
          in cases) {
        final SessionCriteria criteria = filter.toCriteria(
          dayStartMinutes: 0,
          zone: utc,
        );
        final List<LogSessionItem> items = await logItems(criteria);
        final StatsResult stats = await statsFor(
          criteria,
          weekWindow(),
          dayStartMinutes: 0,
        );

        expect(logTotalOf(items), stats.totalMs, reason: name);
        expect(stats.totalMs, minutes * 60 * 1000, reason: name);
      }
    });

    test('per-day and per-plan Log sums match the Stats breakdown', () async {
      final SessionCriteria criteria = SessionFilter(
        planId: kBcsPlanId,
      ).toCriteria(dayStartMinutes: 0, zone: utc);
      final List<LogSessionItem> items = await logItems(criteria);
      final StatsResult stats = await statsFor(
        criteria,
        weekWindow(),
        dayStartMinutes: 0,
      );

      final Map<DateOnly, int> logByDay = <DateOnly, int>{};
      final Map<String, int> logByPlan = <String, int>{};
      for (final LogSessionItem item in items) {
        if (!item.countsTowardDayTotal) continue;
        final int duration = item.activeDuration.inMilliseconds;
        final DateOnly day = StudyDay.studyDayOf(
          item.session.startedAt,
          0,
          utc,
        );
        logByDay.update(day, (int sum) => sum + duration, ifAbsent: () => duration);
        logByPlan.update(
          item.session.planId,
          (int sum) => sum + duration,
          ifAbsent: () => duration,
        );
      }

      expect(logByDay[const DateOnly(2026, 11, 9)], 160 * 60 * 1000);
      expect(logByDay[const DateOnly(2026, 11, 10)], 60 * 60 * 1000);
      expect(logByDay[const DateOnly(2026, 11, 11)], 90 * 60 * 1000);
      expect(logByDay.containsKey(const DateOnly(2026, 11, 12)), isFalse);

      for (final DayStats day in stats.days) {
        expect(logByDay[day.date] ?? 0, day.totalMs, reason: '${day.date}');
      }
      for (final PlanTotal plan in stats.plans) {
        expect(
          logByPlan[plan.planId] ?? 0,
          plan.totalMs,
          reason: plan.planName,
        );
      }
    });

    test('the 04:00 day start keeps Log and Stats Day in agreement', () async {
      final SessionCriteria criteria = SessionFilter().toCriteria(
        dayStartMinutes: 240,
        zone: utc,
      );
      final List<LogSessionItem> items = await logItems(criteria);
      final StatsRangeWindow window = StatsRangeResolver.resolve(
        kind: StatsRangeKind.day,
        selectedDate: const DateOnly(2026, 11, 10),
        dayStartMinutes: 240,
        zone: utc,
      );
      final StatsResult stats = await statsFor(
        criteria,
        window,
        dayStartMinutes: 240,
      );

      final List<LogSessionItem> tuesday = <LogSessionItem>[
        for (final LogSessionItem item in items)
          if (item.countsTowardDayTotal &&
              StudyDay.studyDayOf(item.session.startedAt, 240, utc) ==
                  const DateOnly(2026, 11, 10))
            item,
      ];
      expect(
        tuesday.map((LogSessionItem item) => item.id),
        unorderedEquals(<String>['s4', 's5']),
      );
      expect(stats.sessionCount, 2);
      expect(stats.totalMs, 210 * 60 * 1000);
      expect(stats.totalMs, logTotalOf(tuesday));
    });

    test('a date range at 04:00 narrows both sides identically', () async {
      final SessionCriteria criteria = SessionFilter(
        fromDay: DateTime(2026, 11, 10),
        toDay: DateTime(2026, 11, 10),
      ).toCriteria(dayStartMinutes: 240, zone: utc);
      final List<LogSessionItem> items = await logItems(criteria);
      final StatsRangeWindow window = StatsRangeResolver.resolve(
        kind: StatsRangeKind.day,
        selectedDate: const DateOnly(2026, 11, 10),
        dayStartMinutes: 240,
        zone: utc,
      );
      final StatsResult stats = await statsFor(
        criteria,
        window,
        dayStartMinutes: 240,
      );

      expect(
        items
            .where((LogSessionItem item) => item.countsTowardDayTotal)
            .map((LogSessionItem item) => item.id),
        unorderedEquals(<String>['s4', 's5']),
      );
      expect(logTotalOf(items), 210 * 60 * 1000);
      expect(stats.totalMs, logTotalOf(items));
    });

    test('an archived plan still appears in both sides', () async {
      final SessionCriteria criteria = SessionFilter(
        planId: kOldPlanId,
      ).toCriteria(dayStartMinutes: 0, zone: utc);
      final List<LogSessionItem> items = await logItems(criteria);
      final StatsResult stats = await statsFor(
        criteria,
        weekWindow(),
        dayStartMinutes: 0,
      );

      expect(items.single.id, 's7');
      expect(items.single.planName, 'Old');
      expect(stats.plans.single.planName, 'Old');
      expect(stats.totalMs, 60 * 60 * 1000);
      expect(stats.totalMs, logTotalOf(items));
    });
  });
}
