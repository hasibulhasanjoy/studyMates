@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_summary.dart';
import 'package:studymates/features/dashboard/domain/week_chart_data.dart';

final class _UtcZone implements ZoneRules {
  const _UtcZone();

  @override
  DateTime toWallClock(int utcMs) =>
      DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true);

  @override
  int fromWallClock(DateOnly date, int minuteOfDay) => DateTime.utc(
    date.year,
    date.month,
    date.day,
    minuteOfDay ~/ 60,
    minuteOfDay % 60,
  ).millisecondsSinceEpoch;
}

const DateOnly _selected = DateOnly(2026, 11, 12);
const DateOnly _first = DateOnly(2026, 11, 6);

StatsRangeWindow _weekWindow(DateOnly selected) => StatsRangeResolver.resolve(
  kind: StatsRangeKind.week,
  selectedDate: selected,
  dayStartMinutes: 0,
  zone: const _UtcZone(),
);

PlanSlice _slice(String id, String name, int color, int minutes) => PlanSlice(
  planId: id,
  planName: name,
  planColor: color,
  ms: Duration(minutes: minutes).inMilliseconds,
);

PlanTotal _plan(String id, String name, int color, int minutes) {
  final int ms = Duration(minutes: minutes).inMilliseconds;
  return PlanTotal(
    planId: id,
    planName: name,
    planColor: color,
    totalMs: ms,
    fractionOfTotal: 0,
    subjects: const <SubjectTotal>[],
  );
}

DayStats _day(DateOnly date, List<PlanSlice> slices) {
  int total = 0;
  for (final PlanSlice slice in slices) {
    total += slice.ms;
  }
  return DayStats(
    date: date,
    totalMs: total,
    sessionCount: total == 0 ? 0 : 1,
    planSlices: slices,
    sessions: const <DaySessionEntry>[],
  );
}

StatsResult _result(
  DateOnly selected,
  List<DayStats> days,
  List<PlanTotal> plans,
) {
  int total = 0;
  int studiedDays = 0;
  for (final DayStats day in days) {
    total += day.totalMs;
    if (day.totalMs > 0) studiedDays++;
  }
  return StatsResult(
    window: _weekWindow(selected),
    totalMs: total,
    sessionCount: studiedDays == 0 ? 0 : studiedDays,
    studiedDays: studiedDays,
    averagePerStudiedDayMs: studiedDays == 0 ? 0 : total ~/ studiedDays,
    bestDay: null,
    longestSession: null,
    days: days,
    plans: plans,
  );
}

void main() {
  group('WeekChartData.fromStats', () {
    test('always builds seven consecutive days ending on the selection', () {
      final StatsResult empty = StatsResult.empty(_weekWindow(_selected));
      final WeekChartData data = WeekChartData.fromStats(
        selectedDate: DateTime(2026, 11, 12),
        result: empty,
      );

      expect(data.days, hasLength(7));
      expect(data.days.first.date, DateTime(2026, 11, 6));
      expect(data.days.last.date, DateTime(2026, 11, 12));
      for (int i = 1; i < 7; i++) {
        expect(
          data.days[i].date.difference(data.days[i - 1].date),
          const Duration(days: 1),
        );
      }
      expect(
        data.days.where((WeekChartDay day) => day.isSelectedEnd),
        hasLength(1),
      );
      expect(data.days.last.isSelectedEnd, isTrue);
      expect(
        data.days.every((WeekChartDay day) => day.segments.isEmpty),
        isTrue,
      );
      expect(data.plans, isEmpty);
      expect(data.totalMs, 0);
      expect(data.maxDayMs, 0);
      expect(data.isEmpty, isTrue);
    });

    test('maps day slices and matches the Week summary total', () {
      const int blue = 0xFF5B5BD6;
      const int coral = 0xFFF2705E;
      final StatsResult result = _result(_selected, <DayStats>[
        _day(_first, const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 7), const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 8), const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 9), <PlanSlice>[
          _slice('p-b', 'Plan Beta', coral, 60),
          _slice('p-a', 'Plan Alpha', blue, 30),
        ]),
        _day(const DateOnly(2026, 11, 10), <PlanSlice>[
          _slice('p-b', 'Plan Beta', coral, 30),
        ]),
        _day(const DateOnly(2026, 11, 11), const <PlanSlice>[]),
        _day(_selected, <PlanSlice>[
          _slice('p-a', 'Plan Alpha', blue, 45),
        ]),
      ], <PlanTotal>[
        _plan('p-b', 'Plan Beta', coral, 90),
        _plan('p-a', 'Plan Alpha', blue, 75),
      ]);

      final WeekChartData data = WeekChartData.fromStats(
        selectedDate: DateTime(2026, 11, 12),
        result: result,
      );
      final StatsSummary summary = StatsSummary.from(
        StatsRangeKind.week,
        result,
      );

      expect(data.totalMs, summary.total.inMilliseconds);
      expect(data.totalMs, Duration(minutes: 165).inMilliseconds);
      expect(data.maxDayMs, Duration(minutes: 90).inMilliseconds);
      expect(data.isEmpty, isFalse);
      expect(
        data.plans.map((WeekChartPlan plan) => plan.planName),
        <String>['Plan Beta', 'Plan Alpha'],
      );

      final WeekChartDay monday = data.days[3];
      expect(monday.date, DateTime(2026, 11, 9));
      expect(monday.totalMs, Duration(minutes: 90).inMilliseconds);
      expect(
        monday.segments.map((WeekChartSegment s) => s.planName),
        <String>['Plan Beta', 'Plan Alpha'],
      );
      expect(
        monday.totalMs,
        monday.segments.fold<int>(
          0,
          (int sum, WeekChartSegment s) => sum + s.durationMs,
        ),
      );
      expect(data.days[4].totalMs, Duration(minutes: 30).inMilliseconds);
      expect(data.days[5].totalMs, 0);
      expect(data.days[6].totalMs, Duration(minutes: 45).inMilliseconds);
    });

    test('uses the window-wide plan order on every day, ties by name/id', () {
      const int green = 0xFF2BB5A0;
      const int red = 0xFFF2705E;
      const int indigo = 0xFF5B5BD6;
      final StatsResult result = _result(_selected, <DayStats>[
        _day(_first, const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 7), const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 8), const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 9), const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 10), const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 11), const <PlanSlice>[]),
        _day(_selected, <PlanSlice>[
          _slice('p-a', 'zeta', indigo, 20),
          _slice('p-c', 'alpha', red, 20),
          _slice('p-b', 'Alpha', green, 20),
        ]),
      ], <PlanTotal>[
        _plan('p-a', 'zeta', indigo, 20),
        _plan('p-c', 'alpha', red, 20),
        _plan('p-b', 'Alpha', green, 20),
      ]);

      final WeekChartData data = WeekChartData.fromStats(
        selectedDate: DateTime(2026, 11, 12),
        result: result,
      );

      expect(
        data.plans.map((WeekChartPlan plan) => plan.planId),
        <String>['p-b', 'p-c', 'p-a'],
      );
      expect(
        data.days.last.segments.map((WeekChartSegment s) => s.planId),
        <String>['p-b', 'p-c', 'p-a'],
      );
    });

    test('omits zero-time plans from the legend and the stack', () {
      const int blue = 0xFF5B5BD6;
      final StatsResult result = _result(_selected, <DayStats>[
        _day(_first, const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 7), const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 8), const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 9), const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 10), const <PlanSlice>[]),
        _day(const DateOnly(2026, 11, 11), const <PlanSlice>[]),
        _day(_selected, <PlanSlice>[_slice('p-a', 'Plan A', blue, 30)]),
      ], <PlanTotal>[
        _plan('p-a', 'Plan A', blue, 30),
        _plan('p-z', 'Unused', blue, 0),
      ]);

      final WeekChartData data = WeekChartData.fromStats(
        selectedDate: DateTime(2026, 11, 12),
        result: result,
      );

      expect(data.plans.map((WeekChartPlan p) => p.planId), <String>['p-a']);
      expect(
        data.days.last.segments.map((WeekChartSegment s) => s.planId),
        <String>['p-a'],
      );
    });

    test('crosses month and year boundaries with seven calendar dates', () {
      const DateOnly selected = DateOnly(2027, 1, 2);
      final WeekChartData data = WeekChartData.fromStats(
        selectedDate: DateTime(2027, 1, 2),
        result: StatsResult.empty(_weekWindow(selected)),
      );

      expect(data.days.first.date, DateTime(2026, 12, 27));
      expect(data.days.last.date, DateTime(2027, 1, 2));
      expect(data.days, hasLength(7));
      expect(
        data.days.map((WeekChartDay day) => day.date.day),
        <int>[27, 28, 29, 30, 31, 1, 2],
      );
    });

    test('a missing result day is a zero bar, not a dropped bar', () {
      final StatsResult result = _result(_selected, <DayStats>[
        _day(const DateOnly(2026, 11, 9), <PlanSlice>[
          _slice('p-a', 'Plan A', 0xFF5B5BD6, 60),
        ]),
      ], <PlanTotal>[_plan('p-a', 'Plan A', 0xFF5B5BD6, 60)]);

      final WeekChartData data = WeekChartData.fromStats(
        selectedDate: DateTime(2026, 11, 12),
        result: result,
      );

      expect(data.days, hasLength(7));
      expect(data.days[3].totalMs, Duration(minutes: 60).inMilliseconds);
      expect(data.days[0].totalMs, 0);
      expect(data.days[6].totalMs, 0);
    });
  });
}
