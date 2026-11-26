import 'package:studymates/core/domain/time/date_only.dart';

import 'stats_range.dart';
import 'stats_result.dart';

/// The summary numbers shown above the Stats breakdown (ticket T-28, A16).
///
/// Durations and dates only: formatting belongs to the presentation layer.
sealed class StatsSummary {
  const StatsSummary();

  /// Builds the summary for [mode] from a T-27 [StatsResult].
  ///
  /// T-27 has already chosen the best day (earliest date on a tie) and the
  /// average per studied day, so this is a pure projection.
  factory StatsSummary.from(StatsRangeKind mode, StatsResult result) {
    final Duration total = Duration(milliseconds: result.totalMs);
    return switch (mode) {
      StatsRangeKind.day => DaySummary(
        total: total,
        sessionCount: result.sessionCount,
      ),
      StatsRangeKind.week => WeekSummary(
        total: total,
        dailyAverage: Duration(milliseconds: result.averagePerStudiedDayMs),
        bestDay: result.bestDay?.date,
        bestDayTotal: result.bestDay == null
            ? null
            : Duration(milliseconds: result.bestDay!.totalMs),
      ),
      StatsRangeKind.month => MonthSummary(total: total),
    };
  }

  /// The range total, always present (zero when nothing was logged).
  Duration get total;
}

/// Day: total time plus the number of sessions in the day.
final class DaySummary extends StatsSummary {
  /// Creates a day summary.
  const DaySummary({required this.total, required this.sessionCount});

  @override
  final Duration total;

  /// Sessions attributed to the day.
  final int sessionCount;

  @override
  bool operator ==(Object other) =>
      other is DaySummary &&
      total == other.total &&
      sessionCount == other.sessionCount;

  @override
  int get hashCode => Object.hash(total, sessionCount);
}

/// Week: total, average per studied day, and the best day with its total.
final class WeekSummary extends StatsSummary {
  /// Creates a week summary. [bestDayTotal] is null exactly when [bestDay]
  /// is null.
  const WeekSummary({
    required this.total,
    required this.dailyAverage,
    required this.bestDay,
    required this.bestDayTotal,
  });

  @override
  final Duration total;

  /// [total] divided by the studied days in the window, not by seven.
  final Duration dailyAverage;

  /// The busiest study day, or null when nothing was studied.
  final DateOnly? bestDay;

  /// The total of [bestDay], or null when there is no best day.
  final Duration? bestDayTotal;

  @override
  bool operator ==(Object other) =>
      other is WeekSummary &&
      total == other.total &&
      dailyAverage == other.dailyAverage &&
      bestDay == other.bestDay &&
      bestDayTotal == other.bestDayTotal;

  @override
  int get hashCode => Object.hash(total, dailyAverage, bestDay, bestDayTotal);
}

/// Month: just the month total.
final class MonthSummary extends StatsSummary {
  /// Creates a month summary.
  const MonthSummary({required this.total});

  @override
  final Duration total;

  @override
  bool operator ==(Object other) =>
      other is MonthSummary && total == other.total;

  @override
  int get hashCode => total.hashCode;
}
