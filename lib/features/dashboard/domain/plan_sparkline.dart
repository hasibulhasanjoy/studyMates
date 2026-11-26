import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';

import 'stats_session.dart';

/// Number of study days a Plan Detail sparkline shows (UI spec §5.10).
const int kPlanSparklineDays = 7;

/// One point of the Plan Detail sparkline: a study day and the plan's
/// completed time attributed to it.
final class SparklinePoint {
  /// Creates a point.
  const SparklinePoint({required this.studyDay, required this.durationMs});

  /// The study day (oldest first across a series).
  final DateOnly studyDay;

  /// Studied milliseconds of the plan on that day; 0 for a rest day.
  final int durationMs;

  @override
  bool operator ==(Object other) =>
      other is SparklinePoint &&
      studyDay == other.studyDay &&
      durationMs == other.durationMs;

  @override
  int get hashCode => Object.hash(studyDay, durationMs);

  @override
  String toString() => 'SparklinePoint($studyDay, $durationMs ms)';
}

/// Builds the last [days] study days for [planId], oldest first (ticket
/// T-32).
///
/// A session counts wholly toward [StudyDay.studyDayOf] its `started_at`,
/// using the current [dayStartMinutes], so changing the setting re-buckets
/// history (functional spec §11). Other plans, sessions outside the window
/// and open segments contribute nothing. The result always holds exactly
/// [days] points; the last one is the current study day of [nowMs].
List<SparklinePoint> buildPlanSparkline({
  required Iterable<StatsSession> sessions,
  required String planId,
  required int nowMs,
  required int dayStartMinutes,
  required ZoneRules zone,
  int days = kPlanSparklineDays,
}) {
  if (days <= 0) return const <SparklinePoint>[];

  final DateOnly today = StudyDay.studyDayOf(nowMs, dayStartMinutes, zone);
  final DateOnly first = today.addDays(-(days - 1));
  final Map<DateOnly, int> totals = <DateOnly, int>{
    for (int i = 0; i < days; i++) first.addDays(i): 0,
  };

  for (final StatsSession session in sessions) {
    if (session.planId != planId) continue;
    final DateOnly day = StudyDay.studyDayOf(
      session.startedAtMs,
      dayStartMinutes,
      zone,
    );
    final int? current = totals[day];
    if (current == null) continue;
    totals[day] = current + session.durationMs;
  }

  return <SparklinePoint>[
    for (final MapEntry<DateOnly, int> entry in totals.entries)
      SparklinePoint(studyDay: entry.key, durationMs: entry.value),
  ];
}

/// The largest value in [points], or 0 when every point is a rest day.
///
/// The painter scales peaks with this, so an all-zero series cannot divide
/// by zero.
int sparklineMax(List<SparklinePoint> points) {
  int max = 0;
  for (final SparklinePoint point in points) {
    if (point.durationMs > max) max = point.durationMs;
  }
  return max;
}

/// Total studied milliseconds across [points].
int sparklineTotalMs(List<SparklinePoint> points) {
  int total = 0;
  for (final SparklinePoint point in points) {
    total += point.durationMs;
  }
  return total;
}
