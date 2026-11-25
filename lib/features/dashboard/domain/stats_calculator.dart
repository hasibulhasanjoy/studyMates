import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';

import 'stats_range.dart';
import 'stats_result.dart';
import 'stats_session.dart';

/// Turns the completed sessions of one range into every dashboard number
/// (functional spec §12 step 3-5).
///
/// Pure and deterministic: no I/O, no clock, no Flutter. The input order does
/// not matter and the input list is never mutated. Sessions are grouped by
/// [StudyDay.studyDayOf] in one pass, then aggregated in a second pass over
/// the window's days, so the cost is linear in the session count.
abstract final class StatsCalculator {
  /// Aggregates [sessions] for [window] under [dayStartMinutes] in [zone].
  ///
  /// A session whose study day falls outside [window] is ignored (defensive:
  /// repository output never does). Durations come from
  /// [StatsSession.durationMs]; an open segment inside a COMPLETED session
  /// contributes 0.
  static StatsResult calculate({
    required StatsRangeWindow window,
    required List<StatsSession> sessions,
    required int dayStartMinutes,
    required ZoneRules zone,
  }) {
    final List<DateOnly> days = window.days;
    final Map<DateOnly, _DayAccumulator> byDay =
        <DateOnly, _DayAccumulator>{
          for (final DateOnly day in days) day: _DayAccumulator(day),
        };
    // The end instant of each day's window, for `continuesPastDayEnd`.
    final Map<DateOnly, int> dayEnds = <DateOnly, int>{
      for (final DateOnly day in days)
        day: StudyDay.studyDayRange(day, dayStartMinutes, zone).end,
    };
    final Map<String, _PlanAccumulator> plans = <String, _PlanAccumulator>{};

    int totalMs = 0;
    int sessionCount = 0;
    StatsSession? longest;
    int longestDurationMs = 0;

    for (final StatsSession session in sessions) {
      final DateOnly day = StudyDay.studyDayOf(
        session.startedAtMs,
        dayStartMinutes,
        zone,
      );
      final _DayAccumulator? dayAcc = byDay[day];
      if (dayAcc == null) continue;

      final int durationMs = session.durationMs;
      final int dayEndMs = dayEnds[day]!;

      dayAcc.totalMs += durationMs;
      dayAcc.sessionCount += 1;
      dayAcc.planMs[session.planId] =
          (dayAcc.planMs[session.planId] ?? 0) + durationMs;
      dayAcc.sessions.add(
        DaySessionEntry(
          id: session.id,
          planId: session.planId,
          planName: session.planName,
          planColor: session.planColor,
          subjectId: session.subjectId,
          subjectName: session.subjectName,
          subjectColor: session.subjectColor,
          startedAtMs: session.startedAtMs,
          endedAtMs: session.endedAtMs,
          durationMs: durationMs,
          note: session.note,
          source: session.source,
          needsReview: session.needsReview,
          segments: session.segments,
          continuesPastDayEnd: session.endedAtMs > dayEndMs,
        ),
      );

      totalMs += durationMs;
      sessionCount += 1;

      final _PlanAccumulator plan = plans.putIfAbsent(
        session.planId,
        () => _PlanAccumulator(
          planId: session.planId,
          name: session.planName,
          color: session.planColor,
        ),
      );
      plan.totalMs += durationMs;
      final _SubjectAccumulator subject = plan.subjects.putIfAbsent(
        session.subjectId,
        () => _SubjectAccumulator(
          subjectId: session.subjectId,
          name: session.subjectName,
          color: session.subjectColor,
        ),
      );
      subject.totalMs += durationMs;
      subject.sessionCount += 1;

      if (longest == null ||
          _isLonger(durationMs, session, longestDurationMs, longest)) {
        longest = session;
        longestDurationMs = durationMs;
      }
    }

    final List<_PlanAccumulator> planOrder = plans.values.toList()
      ..sort(_comparePlans);

    final List<DayStats> dayStatsList = <DayStats>[];
    int studiedDays = 0;
    DayTotal? bestDay;

    for (final DateOnly day in days) {
      final _DayAccumulator dayAcc = byDay[day]!;
      if (dayAcc.totalMs > 0) {
        studiedDays += 1;
        // Strict `>` keeps the earliest date on a tie.
        if (bestDay == null || dayAcc.totalMs > bestDay.totalMs) {
          bestDay = DayTotal(date: day, totalMs: dayAcc.totalMs);
        }
      }

      dayAcc.sessions.sort(_compareSessions);

      final List<PlanSlice> slices = <PlanSlice>[];
      for (final _PlanAccumulator plan in planOrder) {
        final int? ms = dayAcc.planMs[plan.planId];
        if (ms == null || ms <= 0) continue;
        slices.add(
          PlanSlice(
            planId: plan.planId,
            planName: plan.name,
            planColor: plan.color,
            ms: ms,
          ),
        );
      }

      dayStatsList.add(
        DayStats(
          date: day,
          totalMs: dayAcc.totalMs,
          sessionCount: dayAcc.sessionCount,
          planSlices: slices,
          sessions: dayAcc.sessions,
        ),
      );
    }

    final List<PlanTotal> planTotals = <PlanTotal>[
      for (final _PlanAccumulator plan in planOrder)
        PlanTotal(
          planId: plan.planId,
          planName: plan.name,
          planColor: plan.color,
          totalMs: plan.totalMs,
          fractionOfTotal: totalMs == 0 ? 0.0 : plan.totalMs / totalMs,
          subjects: _subjectTotals(plan),
        ),
    ];

    return StatsResult(
      window: window,
      totalMs: totalMs,
      sessionCount: sessionCount,
      studiedDays: studiedDays,
      averagePerStudiedDayMs: studiedDays == 0
          ? 0
          : (totalMs / studiedDays).round(),
      bestDay: bestDay,
      longestSession: longest == null
          ? null
          : LongestSession(
              id: longest.id,
              durationMs: longestDurationMs,
              startedAtMs: longest.startedAtMs,
              planName: longest.planName,
              subjectName: longest.subjectName,
            ),
      days: dayStatsList,
      plans: planTotals,
    );
  }

  static bool _isLonger(
    int durationMs,
    StatsSession candidate,
    int bestDurationMs,
    StatsSession best,
  ) {
    if (durationMs != bestDurationMs) return durationMs > bestDurationMs;
    if (candidate.startedAtMs != best.startedAtMs) {
      return candidate.startedAtMs < best.startedAtMs;
    }
    return candidate.id.compareTo(best.id) < 0;
  }

  static int _compareSessions(DaySessionEntry a, DaySessionEntry b) {
    final int byStart = a.startedAtMs.compareTo(b.startedAtMs);
    if (byStart != 0) return byStart;
    return a.id.compareTo(b.id);
  }

  static int _comparePlans(_PlanAccumulator a, _PlanAccumulator b) {
    final int byTotal = b.totalMs.compareTo(a.totalMs);
    if (byTotal != 0) return byTotal;
    final int byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.planId.compareTo(b.planId);
  }

  static int _compareSubjects(_SubjectAccumulator a, _SubjectAccumulator b) {
    final int byTotal = b.totalMs.compareTo(a.totalMs);
    if (byTotal != 0) return byTotal;
    // The No subject bucket goes last on a tie.
    if (a.subjectId == null && b.subjectId != null) return 1;
    if (a.subjectId != null && b.subjectId == null) return -1;
    final int byName = (a.name ?? '').toLowerCase().compareTo(
      (b.name ?? '').toLowerCase(),
    );
    if (byName != 0) return byName;
    return (a.subjectId ?? '').compareTo(b.subjectId ?? '');
  }

  static List<SubjectTotal> _subjectTotals(_PlanAccumulator plan) {
    final List<_SubjectAccumulator> subjects = plan.subjects.values.toList()
      ..sort(_compareSubjects);
    return <SubjectTotal>[
      for (final _SubjectAccumulator subject in subjects)
        SubjectTotal(
          subjectId: subject.subjectId,
          subjectName: subject.name,
          subjectColor: subject.color,
          totalMs: subject.totalMs,
          fractionOfPlan: plan.totalMs == 0
              ? 0.0
              : subject.totalMs / plan.totalMs,
          sessionCount: subject.sessionCount,
        ),
    ];
  }
}

final class _DayAccumulator {
  _DayAccumulator(this.date);

  final DateOnly date;
  int totalMs = 0;
  int sessionCount = 0;
  final Map<String, int> planMs = <String, int>{};
  final List<DaySessionEntry> sessions = <DaySessionEntry>[];
}

final class _PlanAccumulator {
  _PlanAccumulator({
    required this.planId,
    required this.name,
    required this.color,
  });

  final String planId;
  final String name;
  final int color;
  int totalMs = 0;
  final Map<String?, _SubjectAccumulator> subjects =
      <String?, _SubjectAccumulator>{};
}

final class _SubjectAccumulator {
  _SubjectAccumulator({
    required this.subjectId,
    required this.name,
    required this.color,
  });

  final String? subjectId;
  final String? name;
  final int? color;
  int totalMs = 0;
  int sessionCount = 0;
}
