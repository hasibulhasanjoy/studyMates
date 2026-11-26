import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_summary.dart';

const Duration twoAndHalfHours = Duration(hours: 2, minutes: 30);

StatsRangeWindow window(
  StatsRangeKind kind,
  DateOnly first, {
  int dayCount = 1,
}) {
  final List<DateOnly> days = [
    for (int i = 0; i < dayCount; i++)
      DateOnly(first.year, first.month, first.day + i),
  ];
  return StatsRangeWindow(
    kind: kind,
    selectedDate: days.last,
    firstDay: days.first,
    lastDay: days.last,
    startMs: 0,
    endMs: 1,
    days: days,
  );
}

StatsResult result({
  required StatsRangeWindow range,
  required int totalMs,
  int sessionCount = 0,
  int studiedDays = 0,
  int averageMs = 0,
  DayTotal? bestDay,
}) => StatsResult(
  window: range,
  totalMs: totalMs,
  sessionCount: sessionCount,
  studiedDays: studiedDays,
  averagePerStudiedDayMs: averageMs,
  bestDay: bestDay,
  longestSession: null,
  days: const <DayStats>[],
  plans: const <PlanTotal>[],
);

void main() {
  test('Day summary carries the total and session count', () {
    final StatsResult r = result(
      range: window(StatsRangeKind.day, const DateOnly(2026, 11, 11)),
      totalMs: twoAndHalfHours.inMilliseconds,
      sessionCount: 3,
    );

    final StatsSummary summary = StatsSummary.from(StatsRangeKind.day, r);
    expect(summary, isA<DaySummary>());
    final DaySummary day = summary as DaySummary;
    expect(day.total, twoAndHalfHours);
    expect(day.sessionCount, 3);
  });

  test('Week summary averages over studied days, not seven', () {
    final StatsResult r = result(
      range: window(
        StatsRangeKind.week,
        const DateOnly(2026, 11, 5),
        dayCount: 7,
      ),
      totalMs: const Duration(hours: 4).inMilliseconds,
      sessionCount: 2,
      studiedDays: 2,
      averageMs: const Duration(hours: 2).inMilliseconds,
      bestDay: const DayTotal(date: DateOnly(2026, 11, 7), totalMs: 9000000),
    );

    final WeekSummary week =
        StatsSummary.from(StatsRangeKind.week, r) as WeekSummary;
    expect(week.total, const Duration(hours: 4));
    expect(week.dailyAverage, const Duration(hours: 2));
    expect(week.bestDay, const DateOnly(2026, 11, 7));
    expect(week.bestDayTotal, const Duration(milliseconds: 9000000));
  });

  test('an empty week has a zero average and no best day', () {
    final StatsRangeWindow range = window(
      StatsRangeKind.week,
      const DateOnly(2026, 11, 5),
      dayCount: 7,
    );
    final WeekSummary week = StatsSummary.from(
      StatsRangeKind.week,
      StatsResult.empty(range),
    ) as WeekSummary;

    expect(week.total, Duration.zero);
    expect(week.dailyAverage, Duration.zero);
    expect(week.bestDay, isNull);
    expect(week.bestDayTotal, isNull);
  });

  test('Month summary carries the month total', () {
    final StatsResult r = result(
      range: window(
        StatsRangeKind.month,
        const DateOnly(2026, 11, 1),
        dayCount: 30,
      ),
      totalMs: const Duration(hours: 20).inMilliseconds,
    );

    final MonthSummary month =
        StatsSummary.from(StatsRangeKind.month, r) as MonthSummary;
    expect(month.total, const Duration(hours: 20));
  });

  test('an empty result gives a zero total and a null best day', () {
    final StatsRangeWindow range = window(
      StatsRangeKind.week,
      const DateOnly(2026, 11, 5),
      dayCount: 7,
    );
    final StatsResult empty = StatsResult.empty(range);

    final DaySummary day =
        StatsSummary.from(StatsRangeKind.day, empty) as DaySummary;
    expect(day.total, Duration.zero);
    expect(day.sessionCount, 0);

    final WeekSummary week =
        StatsSummary.from(StatsRangeKind.week, empty) as WeekSummary;
    expect(week.bestDay, isNull);
    expect(week.bestDayTotal, isNull);
  });

  test('best day is passed through exactly as the calculator chose it', () {
    final DayTotal tied = const DayTotal(
      date: DateOnly(2026, 11, 6),
      totalMs: 3600000,
    );
    final WeekSummary week = StatsSummary.from(
      StatsRangeKind.week,
      result(
        range: window(
          StatsRangeKind.week,
          const DateOnly(2026, 11, 5),
          dayCount: 7,
        ),
        totalMs: 7200000,
        studiedDays: 2,
        averageMs: 3600000,
        bestDay: tied,
      ),
    ) as WeekSummary;

    expect(week.bestDay, tied.date);
    expect(week.bestDayTotal, const Duration(hours: 1));
  });
}
