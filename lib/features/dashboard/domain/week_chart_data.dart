import 'package:studymates/core/domain/time/date_only.dart';

import 'stats_result.dart';

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// One coloured piece of a day's stacked bar.
final class WeekChartSegment {
  /// Creates a segment.
  const WeekChartSegment({
    required this.planId,
    required this.planName,
    required this.colorArgb,
    required this.durationMs,
  });

  /// Plan id.
  final String planId;

  /// Plan name at read time.
  final String planName;

  /// Plan colour as an ARGB int.
  final int colorArgb;

  /// Studied milliseconds for this plan on the day.
  final int durationMs;

  @override
  bool operator ==(Object other) =>
      other is WeekChartSegment &&
      planId == other.planId &&
      planName == other.planName &&
      colorArgb == other.colorArgb &&
      durationMs == other.durationMs;

  @override
  int get hashCode =>
      Object.hash(planId, planName, colorArgb, durationMs);

  @override
  String toString() =>
      'WeekChartSegment($planName, $durationMs ms, #$colorArgb)';
}

/// One bar in the week chart: a calendar day and its stacked plan slices.
final class WeekChartDay {
  /// Creates a day; [segments] is copied into an unmodifiable list.
  WeekChartDay({
    required this.date,
    required this.totalMs,
    required List<WeekChartSegment> segments,
    required this.isSelectedEnd,
  }) : segments = List<WeekChartSegment>.unmodifiable(segments);

  /// Calendar date (local midnight), oldest first in the chart.
  final DateTime date;

  /// The day's studied milliseconds. It is the sum of [segments], so the
  /// stacked pieces always reach the rod top.
  final int totalMs;

  /// Plans studied that day, in the chart's window-wide stack order.
  final List<WeekChartSegment> segments;

  /// True for the last day (the selected date), drawn with the primary
  /// colour on the X axis.
  final bool isSelectedEnd;

  @override
  bool operator ==(Object other) =>
      other is WeekChartDay &&
      date == other.date &&
      totalMs == other.totalMs &&
      isSelectedEnd == other.isSelectedEnd &&
      _listEquals(segments, other.segments);

  @override
  int get hashCode =>
      Object.hash(date, totalMs, isSelectedEnd, Object.hashAll(segments));

  @override
  String toString() =>
      'WeekChartDay($date, total: $totalMs, segments: ${segments.length})';
}

/// One plan's week total, used by the chart legend and stack order.
final class WeekChartPlan {
  /// Creates a plan total.
  const WeekChartPlan({
    required this.planId,
    required this.planName,
    required this.colorArgb,
    required this.totalMs,
  });

  /// Plan id.
  final String planId;

  /// Plan name at read time.
  final String planName;

  /// Plan colour as an ARGB int.
  final int colorArgb;

  /// Studied milliseconds for the plan across the week.
  final int totalMs;

  @override
  bool operator ==(Object other) =>
      other is WeekChartPlan &&
      planId == other.planId &&
      planName == other.planName &&
      colorArgb == other.colorArgb &&
      totalMs == other.totalMs;

  @override
  int get hashCode => Object.hash(planId, planName, colorArgb, totalMs);

  @override
  String toString() => 'WeekChartPlan($planName, $totalMs ms)';
}

/// Seven stacked bars for the Week Stats view (ticket T-29).
///
/// The data is a projection of [StatsResult]: exactly seven days ending on
/// the selected date, in oldest-first order, with missing days present as
/// zero bars. Plan order is the same on every day and comes from the
/// week-wide ranking in [StatsResult.plans], so the stack legend matches the
/// breakdown below the chart.
final class WeekChartData {
  /// Creates chart data from seven already-built days.
  ///
  /// [totalMs] and [maxDayMs] are derived from [days] so the chart's total
  /// can never drift from its bars.
  WeekChartData({
    required List<WeekChartDay> days,
    required List<WeekChartPlan> plans,
  }) : days = List<WeekChartDay>.unmodifiable(days),
       plans = List<WeekChartPlan>.unmodifiable(plans),
       assert(days.length == 7, 'the week chart always has seven bars'),
       totalMs = _sumDayTotals(days),
       maxDayMs = _maxDayTotal(days);

  /// Builds the seven days ending at [selectedDate] from [result].
  ///
  /// Days are built with calendar fields (not fixed 24-hour durations), so
  /// month/year boundaries and daylight-saving weeks still produce seven
  /// distinct dates. Plans with no time in the week are omitted.
  factory WeekChartData.fromStats({
    required DateTime selectedDate,
    required StatsResult result,
  }) {
    final Map<DateOnly, DayStats> byDate = <DateOnly, DayStats>{
      for (final DayStats day in result.days) day.date: day,
    };

    final List<WeekChartPlan> weekPlans = <WeekChartPlan>[
      for (final PlanTotal plan in result.plans)
        if (plan.totalMs > 0)
          WeekChartPlan(
            planId: plan.planId,
            planName: plan.planName,
            colorArgb: plan.planColor,
            totalMs: plan.totalMs,
          ),
    ]..sort(_comparePlans);

    final List<WeekChartDay> days = <WeekChartDay>[];
    for (int offset = 6; offset >= 0; offset--) {
      final DateTime date = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day - offset,
      );
      final DayStats? stats = byDate[
        DateOnly(date.year, date.month, date.day)
      ];
      final Map<String, int> slicesByPlan = <String, int>{
        for (final PlanSlice slice in stats?.planSlices ?? const <PlanSlice>[])
          slice.planId: slice.ms,
      };

      final List<WeekChartSegment> segments = <WeekChartSegment>[];
      for (final WeekChartPlan plan in weekPlans) {
        final int ms = slicesByPlan[plan.planId] ?? 0;
        if (ms <= 0) continue;
        segments.add(
          WeekChartSegment(
            planId: plan.planId,
            planName: plan.planName,
            colorArgb: plan.colorArgb,
            durationMs: ms,
          ),
        );
      }

      days.add(
        WeekChartDay(
          date: date,
          totalMs: _sumSegments(segments),
          segments: segments,
          isSelectedEnd: offset == 0,
        ),
      );
    }

    return WeekChartData(days: days, plans: weekPlans);
  }

  /// Seven days, oldest first; the last one is the selected date.
  final List<WeekChartDay> days;

  /// Plans with time this week, in stack order (also legend order).
  final List<WeekChartPlan> plans;

  /// Sum of every bar; equals the Week summary's total.
  final int totalMs;

  /// Height of the tallest bar, in milliseconds; 0 for an empty week.
  final int maxDayMs;

  /// True when no day has any studied time.
  bool get isEmpty => totalMs == 0;

  static int _sumDayTotals(List<WeekChartDay> days) {
    int total = 0;
    for (final WeekChartDay day in days) {
      total += day.totalMs;
    }
    return total;
  }

  static int _maxDayTotal(List<WeekChartDay> days) {
    int max = 0;
    for (final WeekChartDay day in days) {
      if (day.totalMs > max) max = day.totalMs;
    }
    return max;
  }

  static int _sumSegments(List<WeekChartSegment> segments) {
    int total = 0;
    for (final WeekChartSegment segment in segments) {
      total += segment.durationMs;
    }
    return total;
  }

  static int _comparePlans(WeekChartPlan a, WeekChartPlan b) {
    final int byTotal = b.totalMs.compareTo(a.totalMs);
    if (byTotal != 0) return byTotal;
    final int byName = a.planName.toLowerCase().compareTo(
      b.planName.toLowerCase(),
    );
    if (byName != 0) return byName;
    return a.planId.compareTo(b.planId);
  }

  @override
  bool operator ==(Object other) =>
      other is WeekChartData &&
      totalMs == other.totalMs &&
      maxDayMs == other.maxDayMs &&
      _listEquals(days, other.days) &&
      _listEquals(plans, other.plans);

  @override
  int get hashCode => Object.hash(
    totalMs,
    maxDayMs,
    Object.hashAll(days),
    Object.hashAll(plans),
  );

  @override
  String toString() =>
      'WeekChartData(days: ${days.length}, plans: ${plans.length}, '
      'total: $totalMs, maxDay: $maxDayMs)';
}
