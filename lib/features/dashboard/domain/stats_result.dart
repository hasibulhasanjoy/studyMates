import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

import 'stats_range.dart';

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Everything the dashboard needs for one range (functional spec §12 step 4).
///
/// Plain immutable data with value equality; every list is unmodifiable.
/// The calculator ([StatsCalculator]) is the only producer in the app.
final class StatsResult {
  /// Creates a result; [days] and [plans] are copied into unmodifiable lists.
  StatsResult({
    required this.window,
    required this.totalMs,
    required this.sessionCount,
    required this.studiedDays,
    required this.averagePerStudiedDayMs,
    required this.bestDay,
    required this.longestSession,
    required List<DayStats> days,
    required List<PlanTotal> plans,
  }) : days = List<DayStats>.unmodifiable(days),
       plans = List<PlanTotal>.unmodifiable(plans);

  /// A zero result for [window]: every day present, no sessions, no plans.
  factory StatsResult.empty(StatsRangeWindow window) {
    return StatsResult(
      window: window,
      totalMs: 0,
      sessionCount: 0,
      studiedDays: 0,
      averagePerStudiedDayMs: 0,
      bestDay: null,
      longestSession: null,
      days: [
        for (final DateOnly day in window.days)
          DayStats(
            date: day,
            totalMs: 0,
            sessionCount: 0,
            planSlices: const <PlanSlice>[],
            sessions: const <DaySessionEntry>[],
          ),
      ],
      plans: const <PlanTotal>[],
    );
  }

  /// The range this result describes.
  final StatsRangeWindow window;

  /// Sum of every session duration in the range.
  final int totalMs;

  /// Number of sessions in the range (zero-length sessions included).
  final int sessionCount;

  /// Study days in the window whose total is greater than zero.
  final int studiedDays;

  /// `totalMs / studiedDays`, rounded to the nearest millisecond; 0 when no
  /// day was studied.
  final int averagePerStudiedDayMs;

  /// The busiest day (earliest date on a tie), or null when no session counts.
  final DayTotal? bestDay;

  /// The longest session, or null when the range is empty.
  final LongestSession? longestSession;

  /// One entry per study day in the window, in date order, gaps included.
  final List<DayStats> days;

  /// Plan totals ranked by time (descending), unmodifiable.
  final List<PlanTotal> plans;

  /// True when the range holds no session at all.
  bool get isEmpty => sessionCount == 0;

  @override
  bool operator ==(Object other) {
    if (other is! StatsResult) return false;
    if (identical(this, other)) return true;
    return window == other.window &&
        totalMs == other.totalMs &&
        sessionCount == other.sessionCount &&
        studiedDays == other.studiedDays &&
        averagePerStudiedDayMs == other.averagePerStudiedDayMs &&
        bestDay == other.bestDay &&
        longestSession == other.longestSession &&
        _listEquals(days, other.days) &&
        _listEquals(plans, other.plans);
  }

  @override
  int get hashCode => Object.hash(
    window,
    totalMs,
    sessionCount,
    studiedDays,
    averagePerStudiedDayMs,
    bestDay,
    longestSession,
    Object.hashAll(days),
    Object.hashAll(plans),
  );

  @override
  String toString() =>
      'StatsResult(${window.kind.name}, total=$totalMs, '
      'sessions=$sessionCount, studiedDays=$studiedDays)';
}

/// One study day inside a result.
final class DayStats {
  /// Creates a day; [planSlices] and [sessions] are copied into unmodifiable
  /// lists.
  DayStats({
    required this.date,
    required this.totalMs,
    required this.sessionCount,
    required List<PlanSlice> planSlices,
    required List<DaySessionEntry> sessions,
  }) : planSlices = List<PlanSlice>.unmodifiable(planSlices),
       sessions = List<DaySessionEntry>.unmodifiable(sessions);

  /// The study day.
  final DateOnly date;

  /// Sum of this day's session durations.
  final int totalMs;

  /// Sessions attributed to this day.
  final int sessionCount;

  /// Stack for charts: one slice per plan studied that day, in the same
  /// window-wide order on every day. Only plans with time appear; the slices
  /// sum to [totalMs].
  final List<PlanSlice> planSlices;

  /// This day's sessions sorted by start, then id. Unmodifiable.
  final List<DaySessionEntry> sessions;

  @override
  bool operator ==(Object other) {
    if (other is! DayStats) return false;
    if (identical(this, other)) return true;
    return date == other.date &&
        totalMs == other.totalMs &&
        sessionCount == other.sessionCount &&
        _listEquals(planSlices, other.planSlices) &&
        _listEquals(sessions, other.sessions);
  }

  @override
  int get hashCode => Object.hash(
    date,
    totalMs,
    sessionCount,
    Object.hashAll(planSlices),
    Object.hashAll(sessions),
  );

  @override
  String toString() => 'DayStats($date, total=$totalMs, count=$sessionCount)';
}

/// One plan's share of a single day's stacked bar.
final class PlanSlice {
  /// Creates a slice.
  const PlanSlice({
    required this.planId,
    required this.planName,
    required this.planColor,
    required this.ms,
  });

  /// Plan id.
  final String planId;

  /// Plan name at read time.
  final String planName;

  /// Plan colour as an ARGB int.
  final int planColor;

  /// Studied milliseconds of this plan on the day.
  final int ms;

  @override
  bool operator ==(Object other) =>
      other is PlanSlice &&
      planId == other.planId &&
      planName == other.planName &&
      planColor == other.planColor &&
      ms == other.ms;

  @override
  int get hashCode => Object.hash(planId, planName, planColor, ms);

  @override
  String toString() => 'PlanSlice($planName, $ms ms)';
}

/// One session inside a day, ready for the Day list and Day Detail (T-31).
final class DaySessionEntry {
  /// Creates an entry; [segments] is copied into an unmodifiable list.
  DaySessionEntry({
    required this.id,
    required this.planId,
    required this.planName,
    required this.planColor,
    required this.subjectId,
    required this.subjectName,
    required this.subjectColor,
    required this.startedAtMs,
    required this.endedAtMs,
    required this.durationMs,
    required this.note,
    required this.source,
    required this.needsReview,
    required List<Segment> segments,
    required this.continuesPastDayEnd,
  }) : segments = List<Segment>.unmodifiable(segments);

  /// Session id.
  final String id;

  /// Plan id.
  final String planId;

  /// Plan name at read time.
  final String planName;

  /// Plan colour as an ARGB int.
  final int planColor;

  /// Subject id, or null for the No subject bucket.
  final String? subjectId;

  /// Subject name at read time, or null.
  final String? subjectName;

  /// Subject colour as an ARGB int, or null to inherit the plan colour.
  final int? subjectColor;

  /// UTC epoch milliseconds.
  final int startedAtMs;

  /// UTC epoch milliseconds.
  final int endedAtMs;

  /// Studied milliseconds (sum of closed segments).
  final int durationMs;

  /// Optional note.
  final String? note;

  /// Timer or manual.
  final SessionSource source;

  /// True when the session needs a review.
  final bool needsReview;

  /// Segment list for the timeline (T-38). Unmodifiable.
  final List<Segment> segments;

  /// True when the session ends strictly after its study day ends; a session
  /// ending exactly at the day end is false.
  final bool continuesPastDayEnd;

  @override
  bool operator ==(Object other) {
    if (other is! DaySessionEntry) return false;
    if (identical(this, other)) return true;
    return id == other.id &&
        planId == other.planId &&
        planName == other.planName &&
        planColor == other.planColor &&
        subjectId == other.subjectId &&
        subjectName == other.subjectName &&
        subjectColor == other.subjectColor &&
        startedAtMs == other.startedAtMs &&
        endedAtMs == other.endedAtMs &&
        durationMs == other.durationMs &&
        note == other.note &&
        source == other.source &&
        needsReview == other.needsReview &&
        continuesPastDayEnd == other.continuesPastDayEnd &&
        _listEquals(segments, other.segments);
  }

  @override
  int get hashCode => Object.hash(
    id,
    planId,
    planName,
    planColor,
    subjectId,
    subjectName,
    subjectColor,
    startedAtMs,
    endedAtMs,
    durationMs,
    note,
    source,
    needsReview,
    continuesPastDayEnd,
    Object.hashAll(segments),
  );

  @override
  String toString() =>
      'DaySessionEntry($id, $planName / ${subjectName ?? 'No subject'}, '
      '$durationMs ms)';
}

/// A study day and its total, used for the best day.
final class DayTotal {
  /// Creates a day total.
  const DayTotal({required this.date, required this.totalMs});

  /// The study day.
  final DateOnly date;

  /// The day's total studied milliseconds.
  final int totalMs;

  @override
  bool operator ==(Object other) =>
      other is DayTotal && date == other.date && totalMs == other.totalMs;

  @override
  int get hashCode => Object.hash(date, totalMs);

  @override
  String toString() => 'DayTotal($date, $totalMs ms)';
}

/// One plan's total inside the range, with its subject breakdown.
final class PlanTotal {
  /// Creates a plan total; [subjects] is copied into an unmodifiable list.
  PlanTotal({
    required this.planId,
    required this.planName,
    required this.planColor,
    required this.totalMs,
    required this.fractionOfTotal,
    required List<SubjectTotal> subjects,
  }) : subjects = List<SubjectTotal>.unmodifiable(subjects);

  /// Plan id.
  final String planId;

  /// Plan name at read time.
  final String planName;

  /// Plan colour as an ARGB int.
  final int planColor;

  /// Studied milliseconds for this plan in the range.
  final int totalMs;

  /// [totalMs] divided by the range total, 0 to 1 (0 when the range is empty).
  final double fractionOfTotal;

  /// Subject totals, ranked, with the No subject bucket last on ties.
  final List<SubjectTotal> subjects;

  @override
  bool operator ==(Object other) {
    if (other is! PlanTotal) return false;
    if (identical(this, other)) return true;
    return planId == other.planId &&
        planName == other.planName &&
        planColor == other.planColor &&
        totalMs == other.totalMs &&
        fractionOfTotal == other.fractionOfTotal &&
        _listEquals(subjects, other.subjects);
  }

  @override
  int get hashCode => Object.hash(
    planId,
    planName,
    planColor,
    totalMs,
    fractionOfTotal,
    Object.hashAll(subjects),
  );

  @override
  String toString() =>
      'PlanTotal($planName, $totalMs ms, ${subjects.length} subjects)';
}

/// One subject's total inside a plan; [subjectId] is null for No subject.
final class SubjectTotal {
  /// Creates a subject total.
  const SubjectTotal({
    required this.subjectId,
    required this.subjectName,
    required this.subjectColor,
    required this.totalMs,
    required this.fractionOfPlan,
    required this.sessionCount,
  });

  /// Subject id, or null for the No subject bucket.
  final String? subjectId;

  /// Subject name at read time, or null.
  final String? subjectName;

  /// Subject colour as an ARGB int, or null to inherit the plan colour.
  final int? subjectColor;

  /// Studied milliseconds for this subject in the range.
  final int totalMs;

  /// [totalMs] divided by the plan total, 0 to 1 (0 when the plan is empty).
  final double fractionOfPlan;

  /// Sessions that used this subject in the range.
  final int sessionCount;

  @override
  bool operator ==(Object other) =>
      other is SubjectTotal &&
      subjectId == other.subjectId &&
      subjectName == other.subjectName &&
      subjectColor == other.subjectColor &&
      totalMs == other.totalMs &&
      fractionOfPlan == other.fractionOfPlan &&
      sessionCount == other.sessionCount;

  @override
  int get hashCode => Object.hash(
    subjectId,
    subjectName,
    subjectColor,
    totalMs,
    fractionOfPlan,
    sessionCount,
  );

  @override
  String toString() =>
      'SubjectTotal(${subjectName ?? 'No subject'}, $totalMs ms)';
}

/// The longest session in the range, for the Day Detail and summary cards.
final class LongestSession {
  /// Creates the longest-session summary.
  const LongestSession({
    required this.id,
    required this.durationMs,
    required this.startedAtMs,
    required this.planName,
    required this.subjectName,
  });

  /// Session id.
  final String id;

  /// Studied milliseconds.
  final int durationMs;

  /// UTC epoch milliseconds of the session start.
  final int startedAtMs;

  /// Plan name at read time.
  final String planName;

  /// Subject name at read time, or null.
  final String? subjectName;

  @override
  bool operator ==(Object other) =>
      other is LongestSession &&
      id == other.id &&
      durationMs == other.durationMs &&
      startedAtMs == other.startedAtMs &&
      planName == other.planName &&
      subjectName == other.subjectName;

  @override
  int get hashCode =>
      Object.hash(id, durationMs, startedAtMs, planName, subjectName);

  @override
  String toString() =>
      'LongestSession($id, $durationMs ms, $planName / '
      '${subjectName ?? 'No subject'})';
}
