import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/stats_breakdown.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';

const int indigo = 0xFF5B5BD6;
const int teal = 0xFF2BB5A0;

SubjectTotal subject(String? id, String? name, int minutes, {int? color}) =>
    SubjectTotal(
      subjectId: id,
      subjectName: name,
      subjectColor: color,
      totalMs: minutes * 60 * 1000,
      fractionOfPlan: 0,
      sessionCount: 1,
    );

PlanTotal plan(
  String id,
  String name,
  int minutes, {
  List<SubjectTotal> subjects = const <SubjectTotal>[],
}) => PlanTotal(
  planId: id,
  planName: name,
  planColor: indigo,
  totalMs: minutes * 60 * 1000,
  fractionOfTotal: 0,
  subjects: subjects,
);

StatsResult result(int totalMinutes, List<PlanTotal> plans) => StatsResult(
  window: StatsRangeWindow(
    kind: StatsRangeKind.week,
    selectedDate: const DateOnly(2026, 11, 11),
    firstDay: const DateOnly(2026, 11, 11),
    lastDay: const DateOnly(2026, 11, 11),
    startMs: 0,
    endMs: 1,
    days: const <DateOnly>[DateOnly(2026, 11, 11)],
  ),
  totalMs: totalMinutes * 60 * 1000,
  sessionCount: 1,
  studiedDays: 1,
  averagePerStudiedDayMs: totalMinutes * 60 * 1000,
  bestDay: null,
  longestSession: null,
  days: const <DayStats>[],
  plans: plans,
);

void main() {
  group('ranking', () {
    test('plans rank by time descending and ties by name A to Z', () {
      final List<PlanBreakdown> rows = buildStatsBreakdown(
        result(300, [
          plan('c', 'Chemistry', 60),
          plan('b', 'Biology', 120),
          plan('a', 'Algebra', 120),
        ]),
      );

      expect(rows.map((PlanBreakdown p) => p.row.name), [
        'Algebra',
        'Biology',
        'Chemistry',
      ]);
    });

    test('subjects rank by time with No subject always last', () {
      final PlanBreakdown planRow = buildStatsBreakdown(
        result(360, [
          plan(
            'p',
            'BCS',
            360,
            subjects: [
              subject(null, null, 180),
              subject('m', 'Math', 60),
              subject('b', 'Bangla', 120),
            ],
          ),
        ]),
      ).single;

      expect(planRow.subjects.map((BreakdownRow r) => r.name), [
        'Bangla',
        'Math',
        kNoSubjectLabel,
      ]);
      expect(planRow.subjects.last.isNoSubject, isTrue);
    });

    test('an archived plan is still included', () {
      final List<PlanBreakdown> rows = buildStatsBreakdown(
        result(60, [plan('old', 'Old plan', 60)]),
      );
      expect(rows.single.row.name, 'Old plan');
    });
  });

  group('percentages', () {
    test('three equal plans get 34/33/33 and sum to 100', () {
      final List<PlanBreakdown> rows = buildStatsBreakdown(
        result(180, [for (int i = 0; i < 3; i++) plan('p$i', 'Plan $i', 60)]),
      );

      expect(rows.map((PlanBreakdown p) => p.row.percent), [34, 33, 33]);
      expect(
        rows.fold<int>(0, (int sum, PlanBreakdown p) => sum + p.row.percent),
        100,
      );
      expect(rows.first.row.percentLabel, '34%');
    });

    test('a single plan is 100 percent', () {
      final PlanBreakdown row = buildStatsBreakdown(
        result(90, [plan('p', 'Only', 90)]),
      ).single;
      expect(row.row.percent, 100);
      expect(row.row.fraction, 1);
    });

    test('subject percent is relative to its plan, not the range', () {
      final List<PlanBreakdown> rows = buildStatsBreakdown(
        result(480, [
          plan(
            'p1',
            'Plan one',
            240,
            subjects: [subject('a', 'A', 180), subject('b', 'B', 60)],
          ),
          plan('p2', 'Plan two', 240),
        ]),
      );

      final PlanBreakdown first = rows.first;
      expect(first.row.percent, 50);
      expect(first.subjects.map((BreakdownRow r) => r.percent), [75, 25]);
      expect(first.subjects.first.fraction, closeTo(0.75, 1e-9));
      expect(first.row.fraction, closeTo(0.5, 1e-9));
    });

    test('allocatePercents sums to exactly 100 for awkward splits', () {
      expect(
        allocatePercents(const [
          Duration(hours: 1),
          Duration(hours: 1),
          Duration(hours: 1),
        ]),
        [34, 33, 33],
      );
      final List<int> six = allocatePercents(
        List<Duration>.filled(6, const Duration(minutes: 10)),
      );
      expect(six.fold<int>(0, (int sum, int p) => sum + p), 100);
      expect(six, [17, 17, 17, 17, 16, 16]);
    });

    test('allocatePercents returns zeros for an empty or zero total', () {
      expect(allocatePercents(const <Duration>[]), isEmpty);
      expect(allocatePercents(const [Duration.zero, Duration.zero]), [0, 0]);
    });
  });

  group('colors and empty result', () {
    test('subjects inherit the shaded plan colour unless they override it', () {
      final PlanBreakdown row = buildStatsBreakdown(
        result(60, [
          plan(
            'p',
            'Plan',
            60,
            subjects: [
              subject('a', 'Inherits', 30),
              subject('b', 'Override', 30, color: teal),
            ],
          ),
        ]),
      ).single;

      expect(row.subjects.first.colorValue, isNot(indigo));
      expect(row.subjects.last.colorValue, teal);
    });

    test('a zero total returns no rows and never divides by zero', () {
      expect(buildStatsBreakdown(result(0, [plan('p', 'Plan', 0)])), isEmpty);
      expect(buildStatsBreakdown(result(0, const <PlanTotal>[])), isEmpty);
    });
  });
}
