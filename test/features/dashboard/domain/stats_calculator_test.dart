import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/dashboard/domain/stats_calculator.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/today_summary.dart';

import '../../../support/tz_zone_rules.dart';

late TzZoneRules dhaka;
late TzZoneRules newYork;

int dhakaAt(int y, int mo, int d, int h, int mi) =>
    dhaka.fromWallClock(DateOnly(y, mo, d), h * 60 + mi);

int nyAt(int y, int mo, int d, int h, int mi) =>
    newYork.fromWallClock(DateOnly(y, mo, d), h * 60 + mi);

int mins(int value) => Duration(minutes: value).inMilliseconds;

Segment seg(String id, int startMs, int endMs) =>
    Segment(id: id, startAt: startMs, endAt: endMs);

StatsSession statSession({
  required String id,
  required List<Segment> segments,
  String planId = 'plan-bcs',
  String planName = 'BCS',
  int planColor = 0xFF5B5BD6,
  String? subjectId,
  String? subjectName,
  int? subjectColor,
  int? startedAtMs,
  int? endedAtMs,
  String? note,
  SessionSource source = SessionSource.timer,
  bool needsReview = false,
}) {
  return StatsSession(
    id: id,
    planId: planId,
    planName: planName,
    planColor: planColor,
    subjectId: subjectId,
    subjectName: subjectName,
    subjectColor: subjectColor,
    startedAtMs: startedAtMs ?? segments.first.startAt,
    endedAtMs: endedAtMs ?? segments.last.endAt ?? segments.first.startAt,
    note: note,
    source: source,
    needsReview: needsReview,
    segments: segments,
  );
}

StatsRangeWindow weekWindow({
  DateOnly selected = const DateOnly(2026, 11, 12),
  int dayStartMinutes = 0,
  required ZoneRules zone,
}) {
  return StatsRangeResolver.resolve(
    kind: StatsRangeKind.week,
    selectedDate: selected,
    dayStartMinutes: dayStartMinutes,
    zone: zone,
  );
}

StatsResult calculate(
  StatsRangeWindow window,
  List<StatsSession> sessions, {
  int dayStartMinutes = 0,
  ZoneRules? zone,
}) {
  return StatsCalculator.calculate(
    window: window,
    sessions: sessions,
    dayStartMinutes: dayStartMinutes,
    zone: zone ?? dhaka,
  );
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
    newYork = TzZoneRules(tz.getLocation('America/New_York'));
  });

  group('empty input', () {
    test('zeros, null best and longest, every window day present', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final StatsResult result = calculate(window, const <StatsSession>[]);

      expect(result.window, window);
      expect(result.totalMs, 0);
      expect(result.sessionCount, 0);
      expect(result.studiedDays, 0);
      expect(result.averagePerStudiedDayMs, 0);
      expect(result.bestDay, isNull);
      expect(result.longestSession, isNull);
      expect(result.plans, isEmpty);
      expect(result.isEmpty, isTrue);
      expect(result.days, hasLength(7));
      for (final DayStats day in result.days) {
        expect(day.totalMs, 0);
        expect(day.sessionCount, 0);
        expect(day.planSlices, isEmpty);
        expect(day.sessions, isEmpty);
      }
      expect(result.days.map((DayStats d) => d.date).toList(), window.days);
      expect(result, StatsResult.empty(window));
    });
  });

  group('functional spec §11 attribution table (Asia/Dhaka)', () {
    test('each row counts toward the documented study day', () {
      final List<({
        int dayStart,
        DateOnly selected,
        int start,
        int end,
        DateOnly expectedDay,
        int expectedMs,
      })>
      rows = [
        (
          dayStart: 0,
          selected: const DateOnly(2026, 11, 9),
          start: dhakaAt(2026, 11, 9, 23, 0),
          end: dhakaAt(2026, 11, 10, 1, 30),
          expectedDay: const DateOnly(2026, 11, 9),
          expectedMs: mins(150),
        ),
        (
          dayStart: 4 * 60,
          selected: const DateOnly(2026, 11, 10),
          start: dhakaAt(2026, 11, 10, 23, 0),
          end: dhakaAt(2026, 11, 11, 1, 30),
          expectedDay: const DateOnly(2026, 11, 10),
          expectedMs: mins(150),
        ),
        (
          dayStart: 4 * 60,
          selected: const DateOnly(2026, 11, 10),
          start: dhakaAt(2026, 11, 11, 3, 0),
          end: dhakaAt(2026, 11, 11, 5, 0),
          expectedDay: const DateOnly(2026, 11, 10),
          expectedMs: mins(120),
        ),
        (
          dayStart: 4 * 60,
          selected: const DateOnly(2026, 11, 11),
          start: dhakaAt(2026, 11, 11, 4, 30),
          end: dhakaAt(2026, 11, 11, 6, 0),
          expectedDay: const DateOnly(2026, 11, 11),
          expectedMs: mins(90),
        ),
      ];

      for (final row in rows) {
        expect(
          StudyDay.studyDayOf(row.start, row.dayStart, dhaka),
          row.expectedDay,
        );

        final StatsRangeWindow window = StatsRangeResolver.resolve(
          kind: StatsRangeKind.day,
          selectedDate: row.selected,
          dayStartMinutes: row.dayStart,
          zone: dhaka,
        );
        final StatsSession session = statSession(
          id: 's',
          subjectId: 'sub-eng',
          subjectName: 'English',
          segments: [seg('s-1', row.start, row.end)],
        );
        final StatsResult result = calculate(
          window,
          [session],
          dayStartMinutes: row.dayStart,
        );
        expect(
          result.totalMs,
          row.expectedMs,
          reason: 'row ${row.dayStart} ${row.start}',
        );
        expect(result.days.single.date, row.selected);
      }
    });
  });

  group('whole-session attribution', () {
    test('a session crossing midnight stays wholly on its start day', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final StatsSession session = statSession(
        id: 's1',
        segments: [
          seg('s1-1', dhakaAt(2026, 11, 9, 23, 0), dhakaAt(2026, 11, 10, 1, 30)),
        ],
      );

      final StatsResult result = calculate(window, [session]);

      expect(result.totalMs, mins(150));
      final DayStats nov9 = result.days[3];
      final DayStats nov10 = result.days[4];
      expect(nov9.date, const DateOnly(2026, 11, 9));
      expect(nov9.totalMs, mins(150));
      expect(nov10.totalMs, 0);
      expect(nov9.sessions.single.continuesPastDayEnd, isTrue);
    });

    test('ending exactly at the day end is not past the day end', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final StatsSession session = statSession(
        id: 's1',
        segments: [
          seg('s1-1', dhakaAt(2026, 11, 9, 22, 0), dhakaAt(2026, 11, 10, 0, 0)),
        ],
      );

      final StatsResult result = calculate(window, [session]);
      final DayStats nov9 = result.days[3];
      expect(nov9.totalMs, mins(120));
      expect(nov9.sessions.single.continuesPastDayEnd, isFalse);
    });
  });

  group('day-start boundary instants', () {
    test('a session starting exactly on the day-start instant belongs there',
        () {
      const int dayStart = 4 * 60;
      final int boundary = dhakaAt(2026, 11, 11, 4, 0);
      final StatsSession onBoundary = statSession(
        id: 'on',
        segments: [seg('on-1', boundary, boundary + mins(30))],
      );
      final StatsSession beforeBoundary = statSession(
        id: 'before',
        segments: [
          seg(
            'before-1',
            boundary - 1,
            boundary - 1 + mins(30),
          ),
        ],
      );

      expect(StudyDay.studyDayOf(boundary, dayStart, dhaka), const DateOnly(2026, 11, 11));
      expect(
        StudyDay.studyDayOf(boundary - 1, dayStart, dhaka),
        const DateOnly(2026, 11, 10),
      );

      final StatsRangeWindow nov11 = StatsRangeResolver.resolve(
        kind: StatsRangeKind.day,
        selectedDate: const DateOnly(2026, 11, 11),
        dayStartMinutes: dayStart,
        zone: dhaka,
      );
      final StatsResult onResult = calculate(
        nov11,
        [onBoundary],
        dayStartMinutes: dayStart,
      );
      expect(onResult.totalMs, mins(30));

      final StatsResult beforeResult = calculate(
        nov11,
        [beforeBoundary],
        dayStartMinutes: dayStart,
      );
      expect(beforeResult.totalMs, 0);

      final StatsRangeWindow nov10 = StatsRangeResolver.resolve(
        kind: StatsRangeKind.day,
        selectedDate: const DateOnly(2026, 11, 10),
        dayStartMinutes: dayStart,
        zone: dhaka,
      );
      expect(
        calculate(nov10, [beforeBoundary], dayStartMinutes: dayStart).totalMs,
        mins(30),
      );
    });
  });

  group('changing the day start re-buckets', () {
    test('the same session moves day but the total stays', () {
      final StatsSession session = statSession(
        id: 's1',
        segments: [
          seg('s1-1', dhakaAt(2026, 11, 12, 1, 30), dhakaAt(2026, 11, 12, 2, 0)),
        ],
      );

      final StatsResult midnight = calculate(
        weekWindow(zone: dhaka),
        [session],
      );
      final StatsResult fourAm = calculate(
        weekWindow(zone: dhaka, dayStartMinutes: 4 * 60),
        [session],
        dayStartMinutes: 4 * 60,
      );

      expect(midnight.totalMs, mins(30));
      expect(fourAm.totalMs, mins(30));
      expect(midnight.days[6].date, const DateOnly(2026, 11, 12));
      expect(midnight.days[6].totalMs, mins(30));
      expect(fourAm.days[5].date, const DateOnly(2026, 11, 11));
      expect(fourAm.days[5].totalMs, mins(30));
      expect(fourAm.days[6].totalMs, 0);
    });
  });

  group('hand-calculated week example', () {
    final DateOnly nov9 = const DateOnly(2026, 11, 9);
    final DateOnly nov11 = const DateOnly(2026, 11, 11);
    final DateOnly nov12 = const DateOnly(2026, 11, 12);

    List<StatsSession> sessions() => [
      // S1: BCS / English, two segments 08:00-08:40 + 09:10-10:00 = 90 min.
      statSession(
        id: 's1',
        subjectId: 'sub-eng',
        subjectName: 'English',
        segments: [
          seg('s1-1', dhakaAt(2026, 11, 9, 8, 0), dhakaAt(2026, 11, 9, 8, 40)),
          seg('s1-2', dhakaAt(2026, 11, 9, 9, 10), dhakaAt(2026, 11, 9, 10, 0)),
        ],
      ),
      // S2: BCS / No subject, 11:00-12:00 = 60 min.
      statSession(
        id: 's2',
        segments: [
          seg('s2-1', dhakaAt(2026, 11, 9, 11, 0), dhakaAt(2026, 11, 9, 12, 0)),
        ],
      ),
      // S6: IELTS / English, 13:00-13:30 = 30 min.
      statSession(
        id: 's6',
        planId: 'plan-ielts',
        planName: 'IELTS',
        planColor: 0xFF00AA55,
        subjectId: 'sub-eng',
        subjectName: 'English',
        segments: [
          seg('s6-1', dhakaAt(2026, 11, 9, 13, 0), dhakaAt(2026, 11, 9, 13, 30)),
        ],
      ),
      // S3: IELTS / English, 07:00-08:40 = 100 min.
      statSession(
        id: 's3',
        planId: 'plan-ielts',
        planName: 'IELTS',
        planColor: 0xFF00AA55,
        subjectId: 'sub-eng',
        subjectName: 'English',
        segments: [
          seg('s3-1', dhakaAt(2026, 11, 11, 7, 0), dhakaAt(2026, 11, 11, 8, 40)),
        ],
      ),
      // S4: IELTS / Listening, 09:00-09:20 = 20 min.
      statSession(
        id: 's4',
        planId: 'plan-ielts',
        planName: 'IELTS',
        planColor: 0xFF00AA55,
        subjectId: 'sub-listen',
        subjectName: 'Listening',
        subjectColor: 0xFFAA5500,
        segments: [
          seg('s4-1', dhakaAt(2026, 11, 11, 9, 0), dhakaAt(2026, 11, 11, 9, 20)),
        ],
      ),
      // S5: BCS / English, 06:00-06:30 = 30 min.
      statSession(
        id: 's5',
        subjectId: 'sub-eng',
        subjectName: 'English',
        segments: [
          seg('s5-1', dhakaAt(2026, 11, 12, 6, 0), dhakaAt(2026, 11, 12, 6, 30)),
        ],
      ),
    ];

    test('totals, counts, studied days, average, best day and longest', () {
      final StatsResult result = calculate(weekWindow(zone: dhaka), sessions());

      expect(result.totalMs, mins(330));
      expect(result.sessionCount, 6);
      expect(result.studiedDays, 3);
      expect(result.averagePerStudiedDayMs, mins(110));
      expect(result.bestDay, DayTotal(date: nov9, totalMs: mins(180)));
      expect(result.longestSession!.id, 's3');
      expect(result.longestSession!.durationMs, mins(100));
      expect(result.longestSession!.planName, 'IELTS');
      expect(result.longestSession!.subjectName, 'English');
      expect(result.longestSession!.startedAtMs, dhakaAt(2026, 11, 11, 7, 0));
      expect(result.isEmpty, isFalse);
    });

    test('every day appears with its hand-calculated total', () {
      final StatsResult result = calculate(weekWindow(zone: dhaka), sessions());

      expect(result.days.map((DayStats d) => d.date).toList(), [
        const DateOnly(2026, 11, 6),
        const DateOnly(2026, 11, 7),
        const DateOnly(2026, 11, 8),
        nov9,
        const DateOnly(2026, 11, 10),
        nov11,
        nov12,
      ]);
      expect(
        result.days.map((DayStats d) => d.totalMs).toList(),
        [0, 0, 0, mins(180), 0, mins(120), mins(30)],
      );
      expect(
        result.days.map((DayStats d) => d.sessionCount).toList(),
        [0, 0, 0, 3, 0, 2, 1],
      );
    });

    test('per-day plan stacks use the window-wide plan order', () {
      final StatsResult result = calculate(weekWindow(zone: dhaka), sessions());

      expect(result.days[3].planSlices, const [
        PlanSlice(planId: 'plan-bcs', planName: 'BCS', planColor: 0xFF5B5BD6, ms: 9000000),
        PlanSlice(planId: 'plan-ielts', planName: 'IELTS', planColor: 0xFF00AA55, ms: 1800000),
      ]);
      expect(result.days[5].planSlices, const [
        PlanSlice(planId: 'plan-ielts', planName: 'IELTS', planColor: 0xFF00AA55, ms: 7200000),
      ]);
      expect(result.days[6].planSlices, const [
        PlanSlice(planId: 'plan-bcs', planName: 'BCS', planColor: 0xFF5B5BD6, ms: 1800000),
      ]);
      expect(result.days[0].planSlices, isEmpty);
    });

    test('plan totals are ranked with fractions', () {
      final StatsResult result = calculate(weekWindow(zone: dhaka), sessions());

      expect(result.plans, hasLength(2));
      expect(result.plans[0].planId, 'plan-bcs');
      expect(result.plans[0].planName, 'BCS');
      expect(result.plans[0].totalMs, mins(180));
      expect(result.plans[0].fractionOfTotal, closeTo(180 / 330, 1e-9));
      expect(result.plans[1].planId, 'plan-ielts');
      expect(result.plans[1].totalMs, mins(150));
      expect(result.plans[1].fractionOfTotal, closeTo(150 / 330, 1e-9));
    });

    test('subject buckets inside each plan, No subject placed by time', () {
      final StatsResult result = calculate(weekWindow(zone: dhaka), sessions());

      final PlanTotal bcs = result.plans[0];
      expect(bcs.subjects, hasLength(2));
      expect(bcs.subjects[0].subjectId, 'sub-eng');
      expect(bcs.subjects[0].subjectName, 'English');
      expect(bcs.subjects[0].totalMs, mins(120));
      expect(bcs.subjects[0].fractionOfPlan, closeTo(2 / 3, 1e-9));
      expect(bcs.subjects[0].sessionCount, 2);
      expect(bcs.subjects[1].subjectId, isNull);
      expect(bcs.subjects[1].subjectName, isNull);
      expect(bcs.subjects[1].totalMs, mins(60));
      expect(bcs.subjects[1].fractionOfPlan, closeTo(1 / 3, 1e-9));
      expect(bcs.subjects[1].sessionCount, 1);

      final PlanTotal ielts = result.plans[1];
      expect(ielts.subjects, hasLength(2));
      expect(ielts.subjects[0].subjectId, 'sub-eng');
      expect(ielts.subjects[0].totalMs, mins(130));
      expect(ielts.subjects[0].fractionOfPlan, closeTo(130 / 150, 1e-9));
      expect(ielts.subjects[0].sessionCount, 2);
      expect(ielts.subjects[1].subjectId, 'sub-listen');
      expect(ielts.subjects[1].totalMs, mins(20));
      expect(ielts.subjects[1].subjectColor, 0xFFAA5500);
      expect(ielts.subjects[1].fractionOfPlan, closeTo(20 / 150, 1e-9));
    });

    test('day session entries are ordered and carry their data', () {
      final StatsResult result = calculate(weekWindow(zone: dhaka), sessions());

      final DayStats monday = result.days[3];
      expect(
        monday.sessions.map((DaySessionEntry e) => e.id).toList(),
        ['s1', 's2', 's6'],
      );
      final DaySessionEntry s1 = monday.sessions.first;
      expect(s1.durationMs, mins(90));
      expect(s1.segments, hasLength(2));
      expect(s1.planName, 'BCS');
      expect(s1.subjectName, 'English');
      expect(s1.startedAtMs, dhakaAt(2026, 11, 9, 8, 0));
      expect(s1.endedAtMs, dhakaAt(2026, 11, 9, 10, 0));
      expect(s1.continuesPastDayEnd, isFalse);
      expect(s1.source, SessionSource.timer);
    });
  });

  group('average and rounding', () {
    test('divides by studied days only and rounds half up', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int startA = dhakaAt(2026, 11, 8, 10, 0);
      final int startB = dhakaAt(2026, 11, 10, 10, 0);
      final List<StatsSession> sessions = [
        statSession(
          id: 'a',
          segments: [seg('a-1', startA, startA + mins(100))],
        ),
        statSession(
          id: 'b',
          segments: [seg('b-1', startB, startB + mins(101) + 1)],
        ),
      ];

      final StatsResult result = calculate(window, sessions);

      expect(result.studiedDays, 2);
      expect(result.totalMs, mins(201) + 1);
      expect(result.averagePerStudiedDayMs, 6030001);
      expect(result.days.where((DayStats d) => d.totalMs > 0), hasLength(2));
    });

    test('no studied day means an average of zero', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int start = dhakaAt(2026, 11, 9, 10, 0);
      final StatsResult result = calculate(window, [
        statSession(id: 'zero', segments: [seg('z-1', start, start)]),
      ]);
      expect(result.studiedDays, 0);
      expect(result.averagePerStudiedDayMs, 0);
      expect(result.bestDay, isNull);
      expect(result.sessionCount, 1);
    });
  });

  group('tie-breaking', () {
    test('best day is the earliest on a tie', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int startA = dhakaAt(2026, 11, 8, 10, 0);
      final int startB = dhakaAt(2026, 11, 10, 10, 0);
      final StatsResult result = calculate(window, [
        statSession(id: 'a', segments: [seg('a-1', startA, startA + mins(60))]),
        statSession(id: 'b', segments: [seg('b-1', startB, startB + mins(60))]),
      ]);
      expect(result.bestDay, const DayTotal(date: DateOnly(2026, 11, 8), totalMs: 3600000));
    });

    test('longest session uses the earliest started_at on a tie', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int early = dhakaAt(2026, 11, 9, 9, 0);
      final int late = dhakaAt(2026, 11, 11, 9, 0);
      final StatsResult result = calculate(window, [
        statSession(id: 'late', segments: [seg('l-1', late, late + mins(60))]),
        statSession(id: 'early', segments: [seg('e-1', early, early + mins(60))]),
      ]);
      expect(result.longestSession!.id, 'early');
    });

    test('longest session uses the smallest id when timestamps match', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int start = dhakaAt(2026, 11, 9, 9, 0);
      final StatsResult result = calculate(window, [
        statSession(id: 's-b', segments: [seg('b-1', start, start + mins(60))]),
        statSession(id: 's-a', segments: [seg('a-1', start, start + mins(60))]),
      ]);
      expect(result.longestSession!.id, 's-a');
    });
  });

  group('subject buckets', () {
    test('No subject goes last on a tie even against a late-sorting name', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int start = dhakaAt(2026, 11, 9, 9, 0);
      final StatsResult result = calculate(window, [
        statSession(
          id: 'with-subject',
          subjectId: 'sub-zebra',
          subjectName: 'Zebra',
          segments: [seg('w-1', start, start + mins(60))],
        ),
        statSession(
          id: 'no-subject',
          segments: [seg('n-1', start + mins(60), start + mins(120))],
        ),
      ]);

      final List<SubjectTotal> subjects = result.plans.single.subjects;
      expect(subjects, hasLength(2));
      expect(subjects[0].subjectId, 'sub-zebra');
      expect(subjects[1].subjectId, isNull);
      expect(subjects[0].fractionOfPlan, closeTo(0.5, 1e-9));
      expect(subjects[1].fractionOfPlan, closeTo(0.5, 1e-9));
    });

    test('the same subject name in two plans stays in separate buckets', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int start = dhakaAt(2026, 11, 9, 9, 0);
      final StatsResult result = calculate(window, [
        statSession(
          id: 'a',
          subjectId: 'sub-eng',
          subjectName: 'English',
          segments: [seg('a-1', start, start + mins(30))],
        ),
        statSession(
          id: 'b',
          planId: 'plan-ielts',
          planName: 'IELTS',
          subjectId: 'sub-eng-2',
          subjectName: 'English',
          segments: [seg('b-1', start + mins(30), start + mins(60))],
        ),
      ]);

      expect(result.plans, hasLength(2));
      for (final PlanTotal plan in result.plans) {
        expect(plan.subjects, hasLength(1));
        expect(plan.subjects.single.subjectName, 'English');
        expect(plan.subjects.single.totalMs, mins(30));
      }
    });

    test('renamed and archived plans/subjects are shown with current names',
        () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int start = dhakaAt(2026, 11, 9, 9, 0);
      final StatsResult result = calculate(window, [
        statSession(
          id: 'a',
          planId: 'plan-archived',
          planName: 'Old plan',
          subjectId: 'sub-archived',
          subjectName: 'Old subject',
          segments: [seg('a-1', start, start + mins(45))],
        ),
        statSession(
          id: 'b',
          planId: 'plan-renamed',
          planName: 'Renamed plan',
          subjectId: 'sub-renamed',
          subjectName: 'English Literature',
          segments: [seg('b-1', start + mins(45), start + mins(60))],
        ),
      ]);

      expect(result.totalMs, mins(60));
      expect(result.sessionCount, 2);
      final PlanTotal old = result.plans.firstWhere(
        (PlanTotal p) => p.planId == 'plan-archived',
      );
      expect(old.planName, 'Old plan');
      expect(old.subjects.single.subjectName, 'Old subject');
      final PlanTotal renamed = result.plans.firstWhere(
        (PlanTotal p) => p.planId == 'plan-renamed',
      );
      expect(renamed.planName, 'Renamed plan');
      expect(renamed.subjects.single.subjectName, 'English Literature');
    });
  });

  group('invariants over generated data', () {
    test('all sums, ranks and fractions agree', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final Random random = Random(7);
      final List<String> planIds = ['plan-a', 'plan-b', 'plan-c'];
      final List<String> planNames = ['Alpha', 'beta', 'Gamma'];
      final List<String?> subjectIds = [null, 'sub-eng', 'sub-math'];
      final List<String?> subjectNames = [null, 'English', 'Math'];
      final List<StatsSession> sessions = <StatsSession>[];

      for (int i = 0; i < 60; i++) {
        final DateOnly day = window.days[random.nextInt(window.days.length)];
        final int start = dhaka.fromWallClock(day, random.nextInt(24 * 60));
        final int duration = random.nextInt(121);
        final int planIndex = random.nextInt(planIds.length);
        final int subjectIndex = random.nextInt(subjectIds.length);
        sessions.add(
          statSession(
            id: 'g$i',
            planId: planIds[planIndex],
            planName: planNames[planIndex],
            subjectId: subjectIds[subjectIndex],
            subjectName: subjectNames[subjectIndex],
            segments: [seg('g$i-1', start, start + mins(duration))],
          ),
        );
      }

      final StatsResult result = calculate(window, sessions);
      final int total = result.totalMs;

      expect(result.sessionCount, sessions.length);
      expect(result.days, hasLength(7));
      expect(result.days.map((DayStats d) => d.date).toList(), window.days);
      expect(
        result.days.fold<int>(0, (int sum, DayStats d) => sum + d.totalMs),
        total,
      );
      expect(
        result.days.fold<int>(
          0,
          (int sum, DayStats d) => sum + d.sessionCount,
        ),
        result.sessionCount,
      );
      expect(
        result.plans.fold<int>(0, (int sum, PlanTotal p) => sum + p.totalMs),
        total,
      );
      expect(
        result.studiedDays,
        result.days.where((DayStats d) => d.totalMs > 0).length,
      );
      expect(
        result.averagePerStudiedDayMs,
        result.studiedDays == 0
            ? 0
            : (total / result.studiedDays).round(),
      );

      for (final DayStats day in result.days) {
        expect(
          day.planSlices.fold<int>(0, (int sum, PlanSlice s) => sum + s.ms),
          day.totalMs,
          reason: 'slices sum to the day total on ${day.date}',
        );
      }

      if (total > 0) {
        expect(
          result.plans.fold<double>(
            0.0,
            (double sum, PlanTotal p) => sum + p.fractionOfTotal,
          ),
          closeTo(1.0, 1e-9),
        );
      }

      for (final PlanTotal plan in result.plans) {
        expect(
          plan.subjects.fold<int>(0, (int sum, SubjectTotal s) => sum + s.totalMs),
          plan.totalMs,
        );
        if (plan.totalMs > 0) {
          expect(
            plan.subjects.fold<double>(
              0.0,
              (double sum, SubjectTotal s) => sum + s.fractionOfPlan,
            ),
            closeTo(1.0, 1e-9),
          );
        }
      }

      int maxDay = 0;
      for (final DayStats day in result.days) {
        maxDay = max(maxDay, day.totalMs);
      }
      if (maxDay == 0) {
        expect(result.bestDay, isNull);
      } else {
        final DayStats first = result.days.firstWhere(
          (DayStats d) => d.totalMs == maxDay,
        );
        expect(result.bestDay, DayTotal(date: first.date, totalMs: maxDay));
      }

      DaySessionEntry? expectedLongest;
      for (final DayStats day in result.days) {
        for (final DaySessionEntry entry in day.sessions) {
          final DaySessionEntry? best = expectedLongest;
          if (best == null ||
              entry.durationMs > best.durationMs ||
              (entry.durationMs == best.durationMs &&
                  (entry.startedAtMs < best.startedAtMs ||
                      (entry.startedAtMs == best.startedAtMs &&
                          entry.id.compareTo(best.id) < 0)))) {
            expectedLongest = entry;
          }
        }
      }
      expect(result.longestSession?.id, expectedLongest?.id);
    });
  });

  group('order independence and immutability', () {
    test('input order does not change the result and the list is not mutated',
        () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int start = dhakaAt(2026, 11, 9, 9, 0);
      final List<StatsSession> sessions = [
        statSession(
          id: 'a',
          planId: 'plan-a',
          planName: 'Alpha',
          segments: [seg('a-1', start, start + mins(30))],
        ),
        statSession(
          id: 'b',
          planId: 'plan-b',
          planName: 'Beta',
          subjectId: 'sub-eng',
          subjectName: 'English',
          segments: [seg('b-1', start, start + mins(30))],
        ),
        statSession(
          id: 'c',
          planId: 'plan-a',
          planName: 'Alpha',
          segments: [seg('c-1', start + mins(30), start + mins(60))],
        ),
      ];
      final List<String> originalOrder =
          sessions.map((StatsSession s) => s.id).toList();

      final StatsResult first = calculate(window, sessions);
      final List<StatsSession> shuffled = List<StatsSession>.of(sessions)
        ..shuffle(Random(11));
      final StatsResult second = calculate(window, shuffled);

      expect(second, first);
      expect(
        sessions.map((StatsSession s) => s.id).toList(),
        originalOrder,
      );
    });

    test('accepts an unmodifiable input list', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int start = dhakaAt(2026, 11, 9, 9, 0);
      final List<StatsSession> sessions = List<StatsSession>.unmodifiable([
        statSession(id: 'a', segments: [seg('a-1', start, start + mins(30))]),
      ]);
      expect(calculate(window, sessions).totalMs, mins(30));
    });
  });

  group('defensive input', () {
    test('an open segment inside a completed session contributes zero', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int start = dhakaAt(2026, 11, 9, 9, 0);
      final StatsSession session = statSession(
        id: 's',
        segments: [
          seg('s-1', start, start + mins(30)),
          Segment(id: 's-2', startAt: start + mins(30), endAt: null),
        ],
      );

      final StatsResult result = calculate(window, [session]);
      expect(result.totalMs, mins(30));
      expect(result.days[3].sessions.single.durationMs, mins(30));
      expect(result.days[3].sessions.single.segments, hasLength(2));
    });

    test('a session with only an open segment counts with zero duration', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int start = dhakaAt(2026, 11, 9, 9, 0);
      final StatsSession session = statSession(
        id: 's',
        segments: [Segment(id: 's-1', startAt: start, endAt: null)],
      );

      final StatsResult result = calculate(window, [session]);
      expect(result.sessionCount, 1);
      expect(result.totalMs, 0);
      expect(result.studiedDays, 0);
      expect(result.isEmpty, isFalse);
      expect(result.longestSession!.id, 's');
      expect(result.longestSession!.durationMs, 0);
    });

    test('a session outside the window is dropped', () {
      final StatsRangeWindow window = weekWindow(zone: dhaka);
      final int start = dhakaAt(2026, 11, 20, 10, 0);
      final StatsResult result = calculate(window, [
        statSession(id: 'outside', segments: [seg('o-1', start, start + mins(30))]),
      ]);

      expect(result.isEmpty, isTrue);
      expect(result.totalMs, 0);
      expect(result.plans, isEmpty);
      expect(result.longestSession, isNull);
      expect(result.days.every((DayStats d) => d.totalMs == 0), isTrue);
    });

    test('valid DST-window input is never dropped', () {
      final StatsRangeWindow spring = StatsRangeResolver.resolve(
        kind: StatsRangeKind.day,
        selectedDate: const DateOnly(2026, 3, 8),
        dayStartMinutes: 0,
        zone: newYork,
      );
      expect(spring.endMs - spring.startMs, 23 * 3600000);
      final List<StatsSession> sessions = [
        for (int hour = 0; hour < 23; hour++)
          statSession(
            id: 'h$hour',
            segments: [
              seg(
                'h$hour-1',
                spring.startMs + hour * 3600000,
                spring.startMs + hour * 3600000 + mins(10),
              ),
            ],
          ),
      ];

      final StatsResult result = StatsCalculator.calculate(
        window: spring,
        sessions: sessions,
        dayStartMinutes: 0,
        zone: newYork,
      );
      expect(result.sessionCount, sessions.length);
      expect(result.totalMs, mins(230));
      expect(result.studiedDays, 1);
    });
  });

  group('window/day agreement property', () {
    test('inside the window iff the study day is one of the window days', () {
      final List<ZoneRules> zones = [dhaka, newYork];
      final List<int> dayStarts = [0, 4 * 60, 23 * 60 + 30];
      final List<({StatsRangeKind kind, DateOnly date})> selections = [
        (kind: StatsRangeKind.day, date: const DateOnly(2026, 3, 8)),
        (kind: StatsRangeKind.week, date: const DateOnly(2026, 3, 8)),
        (kind: StatsRangeKind.month, date: const DateOnly(2026, 3, 31)),
        (kind: StatsRangeKind.week, date: const DateOnly(2027, 1, 3)),
        (kind: StatsRangeKind.month, date: const DateOnly(2026, 11, 30)),
      ];

      for (final ZoneRules zone in zones) {
        for (final int dayStart in dayStarts) {
          for (final selection in selections) {
            final StatsRangeWindow window = StatsRangeResolver.resolve(
              kind: selection.kind,
              selectedDate: selection.date,
              dayStartMinutes: dayStart,
              zone: zone,
            );

            final List<int> probes = <int>[
              window.startMs - 1,
              window.startMs,
              window.endMs - 1,
              window.endMs,
            ];
            for (int i = 0; i + 1 < window.days.length; i++) {
              final int dayEnd = StudyDay.studyDayRange(
                window.days[i],
                dayStart,
                zone,
              ).end;
              probes.addAll([dayEnd - 1, dayEnd, dayEnd + 1]);
            }

            for (final int probe in probes) {
              final bool insideWindow =
                  probe >= window.startMs && probe < window.endMs;
              final DateOnly day = StudyDay.studyDayOf(
                probe,
                dayStart,
                zone,
              );
              expect(
                window.days.contains(day),
                insideWindow,
                reason:
                    'zone=${zone.runtimeType} dayStart=$dayStart '
                    '${selection.kind} ${selection.date} probe=$probe day=$day',
              );
            }
          }
        }
      }
    });
  });

  group('agreement with the existing Today aggregation', () {
    test('a Day window total equals buildTodaySummary total', () {
      final StatsRangeWindow window = StatsRangeResolver.resolve(
        kind: StatsRangeKind.day,
        selectedDate: const DateOnly(2026, 11, 9),
        dayStartMinutes: 0,
        zone: dhaka,
      );
      final List<StatsSession> sessions = [
        statSession(
          id: 's1',
          subjectId: 'sub-eng',
          subjectName: 'English',
          segments: [
            seg('s1-1', dhakaAt(2026, 11, 9, 8, 0), dhakaAt(2026, 11, 9, 8, 40)),
            seg('s1-2', dhakaAt(2026, 11, 9, 9, 10), dhakaAt(2026, 11, 9, 10, 0)),
          ],
        ),
        statSession(
          id: 's2',
          segments: [
            seg('s2-1', dhakaAt(2026, 11, 9, 11, 0), dhakaAt(2026, 11, 9, 12, 0)),
          ],
        ),
      ];
      final StatsResult result = calculate(window, sessions);

      final Map<String, Plan> plans = {
        'plan-bcs': const Plan(
          id: 'plan-bcs',
          name: 'BCS',
          color: 0xFF5B5BD6,
          icon: 'book',
          isArchived: false,
          isDefault: true,
          createdAt: 0,
          updatedAt: 0,
        ),
      };
      final Map<String, Subject> subjects = {
        'sub-eng': const Subject(
          id: 'sub-eng',
          planId: 'plan-bcs',
          name: 'English',
          color: null,
          isArchived: false,
          createdAt: 0,
          updatedAt: 0,
        ),
      };
      final List<Session> domainSessions = [
        for (final StatsSession session in sessions)
          Session(
            id: session.id,
            planId: session.planId,
            subjectId: session.subjectId,
            startedAt: session.startedAtMs,
            endedAt: session.endedAtMs,
            status: SessionStatus.completed,
            source: session.source,
            note: session.note,
            needsReview: session.needsReview,
            createdAt: session.startedAtMs,
            updatedAt: session.endedAtMs,
            segments: session.segments,
          ),
      ];
      final TodaySummary today = buildTodaySummary(
        sessions: domainSessions,
        plans: plans,
        subjects: subjects,
        nowMs: window.endMs,
      );

      expect(today.totalMs, result.totalMs);
      expect(today.totalMs, mins(150));
      expect(today.rows, hasLength(result.sessionCount));
    });
  });
}
