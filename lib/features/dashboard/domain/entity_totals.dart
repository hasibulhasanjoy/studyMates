import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';

import 'stats_calculator.dart';
import 'stats_range.dart';
import 'stats_result.dart';
import 'stats_session.dart';

/// Lifetime (all-time) totals per plan and per subject (ticket T-32).
///
/// Every number comes out of a [StatsResult], the same output the Stats
/// screen renders, so Library cards, detail screens and pickers can never
/// disagree with the dashboard. Nothing here re-sums sessions.
final class EntityTotals {
  /// Creates the lookup tables; every map is copied into an unmodifiable
  /// map.
  EntityTotals({
    required Map<String, int> planTotalMs,
    required Map<String, int> subjectTotalMs,
    required Map<String, int> planNoSubjectMs,
    required this.allTimeMs,
  }) : planTotalMs = Map<String, int>.unmodifiable(planTotalMs),
       subjectTotalMs = Map<String, int>.unmodifiable(subjectTotalMs),
       planNoSubjectMs = Map<String, int>.unmodifiable(planNoSubjectMs);

  /// The empty result: no plan, no subject, 0 ms.
  factory EntityTotals.empty() {
    return EntityTotals(
      planTotalMs: const <String, int>{},
      subjectTotalMs: const <String, int>{},
      planNoSubjectMs: const <String, int>{},
      allTimeMs: 0,
    );
  }

  /// Projects a calculator result onto the lifetime lookup tables.
  ///
  /// Plan totals include sessions without a subject; subject totals are
  /// keyed by subject id (globally unique); the null-subject bucket is kept
  /// per plan so Plan Detail can show a `No subject` row.
  factory EntityTotals.fromStats(StatsResult result) {
    final Map<String, int> planTotals = <String, int>{};
    final Map<String, int> subjectTotals = <String, int>{};
    final Map<String, int> noSubjectTotals = <String, int>{};
    for (final PlanTotal plan in result.plans) {
      if (plan.totalMs != 0) planTotals[plan.planId] = plan.totalMs;
      for (final SubjectTotal subject in plan.subjects) {
        if (subject.totalMs == 0) continue;
        final String? subjectId = subject.subjectId;
        if (subjectId == null) {
          noSubjectTotals[plan.planId] = subject.totalMs;
        } else {
          subjectTotals[subjectId] = subject.totalMs;
        }
      }
    }
    return EntityTotals(
      planTotalMs: planTotals,
      subjectTotalMs: subjectTotals,
      planNoSubjectMs: noSubjectTotals,
      allTimeMs: result.totalMs,
    );
  }

  /// Runs [StatsCalculator] over the lifetime of [sessions] and projects it.
  ///
  /// [sessions] must already be the COMPLETED read model (the repository
  /// filters active rows out), so this factory never decides what counts.
  factory EntityTotals.fromSessions({
    required List<StatsSession> sessions,
    required int dayStartMinutes,
    required ZoneRules zone,
  }) {
    return EntityTotals.fromStats(
      _lifetimeStats(
        sessions: sessions,
        dayStartMinutes: dayStartMinutes,
        zone: zone,
      ),
    );
  }

  /// Plan id -> lifetime studied milliseconds (sessions without a subject
  /// included). Plans with no completed time are absent.
  final Map<String, int> planTotalMs;

  /// Subject id -> lifetime studied milliseconds. Absent means 0.
  final Map<String, int> subjectTotalMs;

  /// Plan id -> lifetime milliseconds of that plan's sessions without a
  /// subject (the `No subject` bucket). Absent means 0.
  final Map<String, int> planNoSubjectMs;

  /// Lifetime studied milliseconds across every plan and subject.
  final int allTimeMs;

  /// Lifetime total of [planId]; 0 for an unknown or unstudied plan.
  int planTotal(String planId) => planTotalMs[planId] ?? 0;

  /// Lifetime total of [subjectId]; 0 for an unknown or unstudied subject.
  int subjectTotal(String subjectId) => subjectTotalMs[subjectId] ?? 0;

  /// `No subject` total of [planId]; 0 when the plan has none.
  int noSubjectTotal(String planId) => planNoSubjectMs[planId] ?? 0;

  @override
  bool operator ==(Object other) {
    if (other is! EntityTotals) return false;
    if (identical(this, other)) return true;
    return allTimeMs == other.allTimeMs &&
        _mapEquals(planTotalMs, other.planTotalMs) &&
        _mapEquals(subjectTotalMs, other.subjectTotalMs) &&
        _mapEquals(planNoSubjectMs, other.planNoSubjectMs);
  }

  @override
  int get hashCode => Object.hash(
    allTimeMs,
    _mapHash(planTotalMs),
    _mapHash(subjectTotalMs),
    _mapHash(planNoSubjectMs),
  );

  @override
  String toString() =>
      'EntityTotals(plans: ${planTotalMs.length}, '
      'subjects: ${subjectTotalMs.length}, allTime: $allTimeMs ms)';
}

/// Aggregates [sessions] over a synthetic window covering every study day
/// they touch.
///
/// All-time is not a Stats range kind, so the window carries
/// [StatsRangeKind.day] and the last study day as placeholders; only the day
/// list and the instant bounds are used by the calculator.
StatsResult _lifetimeStats({
  required List<StatsSession> sessions,
  required int dayStartMinutes,
  required ZoneRules zone,
}) {
  DateOnly? firstDay;
  DateOnly? lastDay;
  for (final StatsSession session in sessions) {
    final DateOnly day = StudyDay.studyDayOf(
      session.startedAtMs,
      dayStartMinutes,
      zone,
    );
    if (firstDay == null || day < firstDay) firstDay = day;
    if (lastDay == null || day > lastDay) lastDay = day;
  }
  if (firstDay == null || lastDay == null) {
    return StatsResult.empty(_emptyWindow());
  }

  final List<DateOnly> days = <DateOnly>[];
  for (DateOnly day = firstDay; day <= lastDay; day = day.addDays(1)) {
    days.add(day);
  }
  return StatsCalculator.calculate(
    window: StatsRangeWindow(
      kind: StatsRangeKind.day,
      selectedDate: lastDay,
      firstDay: firstDay,
      lastDay: lastDay,
      startMs: StudyDay.studyDayRange(firstDay, dayStartMinutes, zone).start,
      endMs: StudyDay.studyDayRange(lastDay, dayStartMinutes, zone).end,
      days: days,
    ),
    sessions: sessions,
    dayStartMinutes: dayStartMinutes,
    zone: zone,
  );
}

StatsRangeWindow _emptyWindow() {
  const DateOnly epoch = DateOnly(1970, 1, 1);
  return StatsRangeWindow(
    kind: StatsRangeKind.day,
    selectedDate: epoch,
    firstDay: epoch,
    lastDay: epoch,
    startMs: 0,
    endMs: 1,
    days: const <DateOnly>[epoch],
  );
}

bool _mapEquals(Map<String, int> a, Map<String, int> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final MapEntry<String, int> entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}

int _mapHash(Map<String, int> map) {
  final List<String> keys = map.keys.toList()..sort();
  return Object.hashAll(<Object?>[
    for (final String key in keys) key,
    for (final String key in keys) map[key],
  ]);
}
