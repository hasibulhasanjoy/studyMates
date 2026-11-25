import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

import '../../../support/tz_zone_rules.dart';

const DateOnly selected = DateOnly(2026, 11, 12);

Segment segment(String id, int start, int? end) =>
    Segment(id: id, startAt: start, endAt: end);

DaySessionEntry entry({
  String id = 's1',
  String planId = 'p1',
  String planName = 'BCS',
  int planColor = 0xFF5B5BD6,
  String? subjectId = 'sub1',
  String? subjectName = 'English',
  int? subjectColor = 0xFF008855,
  int startedAtMs = 1000,
  int endedAtMs = 4000,
  int durationMs = 3000,
  String? note = 'note',
  SessionSource source = SessionSource.timer,
  bool needsReview = false,
  List<Segment> segments = const <Segment>[],
  bool continuesPastDayEnd = false,
}) {
  return DaySessionEntry(
    id: id,
    planId: planId,
    planName: planName,
    planColor: planColor,
    subjectId: subjectId,
    subjectName: subjectName,
    subjectColor: subjectColor,
    startedAtMs: startedAtMs,
    endedAtMs: endedAtMs,
    durationMs: durationMs,
    note: note,
    source: source,
    needsReview: needsReview,
    segments: segments,
    continuesPastDayEnd: continuesPastDayEnd,
  );
}

DayStats day({
  DateOnly date = selected,
  int totalMs = 0,
  int sessionCount = 0,
  List<PlanSlice> planSlices = const <PlanSlice>[],
  List<DaySessionEntry> sessions = const <DaySessionEntry>[],
}) {
  return DayStats(
    date: date,
    totalMs: totalMs,
    sessionCount: sessionCount,
    planSlices: planSlices,
    sessions: sessions,
  );
}

PlanTotal planTotal({
  String planId = 'p1',
  String planName = 'BCS',
  int totalMs = 0,
  double fractionOfTotal = 0,
  List<SubjectTotal> subjects = const <SubjectTotal>[],
}) {
  return PlanTotal(
    planId: planId,
    planName: planName,
    planColor: 0xFF5B5BD6,
    totalMs: totalMs,
    fractionOfTotal: fractionOfTotal,
    subjects: subjects,
  );
}

void main() {
  group('StatsResult', () {
    late StatsRangeWindow window;

    setUpAll(() {
      tzdata.initializeTimeZones();
      window = StatsRangeResolver.resolve(
        kind: StatsRangeKind.day,
        selectedDate: selected,
        dayStartMinutes: 0,
        zone: TzZoneRules(tz.UTC),
      );
    });

    test('empty factory has zeros, null best/longest and every day', () {
      final StatsResult empty = StatsResult.empty(window);

      expect(empty.window, window);
      expect(empty.totalMs, 0);
      expect(empty.sessionCount, 0);
      expect(empty.studiedDays, 0);
      expect(empty.averagePerStudiedDayMs, 0);
      expect(empty.bestDay, isNull);
      expect(empty.longestSession, isNull);
      expect(empty.plans, isEmpty);
      expect(empty.days, hasLength(window.dayCount));
      expect(empty.days.single.date, selected);
      expect(empty.days.single.totalMs, 0);
      expect(empty.days.single.sessionCount, 0);
      expect(empty.days.single.planSlices, isEmpty);
      expect(empty.days.single.sessions, isEmpty);
      expect(empty.isEmpty, isTrue);
    });

    test('empty factory keeps a full week window', () {
      final StatsRangeWindow week = StatsRangeResolver.resolve(
        kind: StatsRangeKind.week,
        selectedDate: selected,
        dayStartMinutes: 0,
        zone: TzZoneRules(tz.UTC),
      );
      final StatsResult empty = StatsResult.empty(week);
      expect(empty.days, hasLength(7));
      expect(empty.days.first.date, week.firstDay);
      expect(empty.days.last.date, week.lastDay);
    });

    test('value equality and hashCode', () {
      StatsResult build(int total) => StatsResult(
        window: window,
        totalMs: total,
        sessionCount: 1,
        studiedDays: 1,
        averagePerStudiedDayMs: total,
        bestDay: DayTotal(date: selected, totalMs: total),
        longestSession: const LongestSession(
          id: 's1',
          durationMs: 3000,
          startedAtMs: 1000,
          planName: 'BCS',
          subjectName: 'English',
        ),
        days: [day(totalMs: total, sessionCount: 1)],
        plans: [planTotal(totalMs: total, fractionOfTotal: 1)],
      );

      expect(build(3000), build(3000));
      expect(build(3000).hashCode, build(3000).hashCode);
      expect(build(3000), isNot(build(3001)));
    });

    test('days and plans are unmodifiable', () {
      final StatsResult result = StatsResult.empty(window);
      expect(() => result.days.add(day()), throwsUnsupportedError);
      expect(() => result.plans.add(planTotal()), throwsUnsupportedError);
    });

    test('isEmpty is false when only a zero-length session exists', () {
      final StatsResult result = StatsResult(
        window: window,
        totalMs: 0,
        sessionCount: 1,
        studiedDays: 0,
        averagePerStudiedDayMs: 0,
        bestDay: null,
        longestSession: const LongestSession(
          id: 'zero',
          durationMs: 0,
          startedAtMs: 1000,
          planName: 'BCS',
          subjectName: null,
        ),
        days: [day(sessionCount: 1)],
        plans: const <PlanTotal>[],
      );
      expect(result.isEmpty, isFalse);
    });
  });

  group('DayStats', () {
    test('value equality includes slices, entries and counts', () {
      final DayStats a = day(
        totalMs: 3000,
        sessionCount: 1,
        planSlices: const [
          PlanSlice(planId: 'p1', planName: 'BCS', planColor: 1, ms: 3000),
        ],
        sessions: [entry()],
      );
      final DayStats b = day(
        totalMs: 3000,
        sessionCount: 1,
        planSlices: const [
          PlanSlice(planId: 'p1', planName: 'BCS', planColor: 1, ms: 3000),
        ],
        sessions: [entry()],
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(day(totalMs: 3001, sessionCount: 1)));
    });

    test('slices and sessions are unmodifiable', () {
      final DayStats d = day();
      expect(
        () => d.planSlices.add(
          const PlanSlice(planId: 'p', planName: 'P', planColor: 0, ms: 1),
        ),
        throwsUnsupportedError,
      );
      expect(() => d.sessions.add(entry()), throwsUnsupportedError);
    });
  });

  group('PlanSlice and DayTotal', () {
    test('value equality', () {
      const PlanSlice a = PlanSlice(
        planId: 'p1',
        planName: 'BCS',
        planColor: 0xFF5B5BD6,
        ms: 100,
      );
      const PlanSlice b = PlanSlice(
        planId: 'p1',
        planName: 'BCS',
        planColor: 0xFF5B5BD6,
        ms: 100,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        a,
        isNot(
          const PlanSlice(
            planId: 'p1',
            planName: 'BCS',
            planColor: 0xFF5B5BD6,
            ms: 101,
          ),
        ),
      );

      expect(
        const DayTotal(date: selected, totalMs: 100),
        const DayTotal(date: selected, totalMs: 100),
      );
      expect(
        const DayTotal(date: selected, totalMs: 100),
        isNot(const DayTotal(date: selected, totalMs: 101)),
      );
    });
  });

  group('PlanTotal and SubjectTotal', () {
    test('value equality includes subjects', () {
      final PlanTotal a = planTotal(
        totalMs: 3000,
        fractionOfTotal: 1,
        subjects: const [
          SubjectTotal(
            subjectId: 'sub1',
            subjectName: 'English',
            subjectColor: null,
            totalMs: 2000,
            fractionOfPlan: 2 / 3,
            sessionCount: 1,
          ),
          SubjectTotal(
            subjectId: null,
            subjectName: null,
            subjectColor: null,
            totalMs: 1000,
            fractionOfPlan: 1 / 3,
            sessionCount: 1,
          ),
        ],
      );
      final PlanTotal b = planTotal(
        totalMs: 3000,
        fractionOfTotal: 1,
        subjects: const [
          SubjectTotal(
            subjectId: 'sub1',
            subjectName: 'English',
            subjectColor: null,
            totalMs: 2000,
            fractionOfPlan: 2 / 3,
            sessionCount: 1,
          ),
          SubjectTotal(
            subjectId: null,
            subjectName: null,
            subjectColor: null,
            totalMs: 1000,
            fractionOfPlan: 1 / 3,
            sessionCount: 1,
          ),
        ],
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(planTotal(totalMs: 3000, fractionOfTotal: 1)));
    });

    test('subjects are unmodifiable', () {
      final PlanTotal p = planTotal();
      expect(
        () => p.subjects.add(
          const SubjectTotal(
            subjectId: null,
            subjectName: null,
            subjectColor: null,
            totalMs: 0,
            fractionOfPlan: 0,
            sessionCount: 0,
          ),
        ),
        throwsUnsupportedError,
      );
    });
  });

  group('DaySessionEntry', () {
    test('value equality includes segments and flags', () {
      final DaySessionEntry a = entry(
        segments: [segment('g1', 1, 2)],
        continuesPastDayEnd: true,
      );
      final DaySessionEntry b = entry(
        segments: [segment('g1', 1, 2)],
        continuesPastDayEnd: true,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(entry(segments: [segment('g1', 1, 3)])));
      expect(a, isNot(entry(continuesPastDayEnd: false)));
      expect(
        a,
        isNot(
          entry(
            segments: [segment('g1', 1, 2)],
            continuesPastDayEnd: true,
            needsReview: true,
          ),
        ),
      );
    });

    test('segments are unmodifiable', () {
      final DaySessionEntry e = entry(segments: [segment('g1', 1, 2)]);
      expect(() => e.segments.add(segment('g2', 3, 4)), throwsUnsupportedError);
    });

    test('carries a null subject and a manual source', () {
      final DaySessionEntry e = entry(
        subjectId: null,
        subjectName: null,
        subjectColor: null,
        source: SessionSource.manual,
      );
      expect(e.subjectId, isNull);
      expect(e.subjectName, isNull);
      expect(e.source, SessionSource.manual);
    });
  });

  group('LongestSession', () {
    test('value equality', () {
      const LongestSession a = LongestSession(
        id: 's1',
        durationMs: 100,
        startedAtMs: 5,
        planName: 'BCS',
        subjectName: null,
      );
      const LongestSession b = LongestSession(
        id: 's1',
        durationMs: 100,
        startedAtMs: 5,
        planName: 'BCS',
        subjectName: null,
      );
      const LongestSession c = LongestSession(
        id: 's2',
        durationMs: 100,
        startedAtMs: 5,
        planName: 'BCS',
        subjectName: null,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });
  });
}
