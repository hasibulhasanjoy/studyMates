import '../../domain/time/date_only.dart';
import '../../domain/time/study_day.dart';
import '../../domain/time/zone_rules.dart';

/// A filter selection shared by the Log and Stats screens (ticket T-33).
///
/// A filter has at most one *scope*: a plan or a subject, never both
/// (decision D3). A subject belongs to exactly one plan, so selecting a
/// subject already implies its plan. [fromDay] and [toDay] are inclusive
/// study days (date-only); they are converted to instants only when a query
/// is built, because the conversion depends on the current day-start setting
/// and zone (decision D8).
final class SessionFilter {
  /// Creates a filter. [fromDay] and [toDay] are normalised to date-only
  /// values in the local calendar (any time of day is dropped).
  SessionFilter({
    this.planId,
    this.subjectId,
    DateTime? fromDay,
    DateTime? toDay,
  }) : fromDay = _dateOnly(fromDay),
       toDay = _dateOnly(toDay) {
    assert(
      planId == null || subjectId == null,
      'a filter is either a plan or a subject, never both',
    );
    assert(
      (this.fromDay == null) == (this.toDay == null),
      'fromDay and toDay must be set together',
    );
    assert(
      this.fromDay == null || !this.fromDay!.isAfter(this.toDay!),
      'fromDay must not be after toDay',
    );
  }

  /// The selected plan, or null when no plan scope is active.
  final String? planId;

  /// The selected subject, or null when no subject scope is active.
  final String? subjectId;

  /// First inclusive study day, date-only, or null without a date range.
  final DateTime? fromDay;

  /// Last inclusive study day, date-only, or null without a date range.
  final DateTime? toDay;

  /// True when no scope and no date range are set.
  bool get isEmpty => planId == null && subjectId == null && fromDay == null;

  /// True when a plan or a subject is selected.
  bool get hasScope => planId != null || subjectId != null;

  /// True when both range ends are set.
  bool get hasDateRange => fromDay != null && toDay != null;

  /// Returns a copy scoped to [planId] (clears the subject, keeps dates).
  SessionFilter withPlan(String planId) {
    return SessionFilter(planId: planId, fromDay: fromDay, toDay: toDay);
  }

  /// Returns a copy scoped to [subjectId] (clears the plan, keeps dates).
  SessionFilter withSubject(String subjectId) {
    return SessionFilter(
      subjectId: subjectId,
      fromDay: fromDay,
      toDay: toDay,
    );
  }

  /// Returns a copy without plan or subject, keeping any date range.
  SessionFilter withoutScope() {
    return SessionFilter(fromDay: fromDay, toDay: toDay);
  }

  /// Returns a copy with the inclusive study-day range [from]..[to].
  SessionFilter withDateRange(DateTime from, DateTime to) {
    return SessionFilter(
      planId: planId,
      subjectId: subjectId,
      fromDay: from,
      toDay: to,
    );
  }

  /// Returns a copy without a date range, keeping the scope.
  SessionFilter withoutDateRange() {
    return SessionFilter(planId: planId, subjectId: subjectId);
  }

  /// Builds the repository criteria for this filter.
  ///
  /// The date range becomes the half-open instant interval
  /// `[studyDayRange(fromDay).start, studyDayRange(toDay).end)`, using
  /// [dayStartMinutes] and [zone] at read time (decision D8). Without a range
  /// the instant bounds stay null. The repository never sees study days or
  /// settings.
  SessionCriteria toCriteria({
    required int dayStartMinutes,
    required ZoneRules zone,
  }) {
    int? startedFromMs;
    int? startedToMsExclusive;
    final DateTime? from = fromDay;
    final DateTime? to = toDay;
    if (from != null && to != null) {
      startedFromMs = StudyDay.studyDayRange(
        DateOnly(from.year, from.month, from.day),
        dayStartMinutes,
        zone,
      ).start;
      startedToMsExclusive = StudyDay.studyDayRange(
        DateOnly(to.year, to.month, to.day),
        dayStartMinutes,
        zone,
      ).end;
    }
    return SessionCriteria(
      planId: planId,
      subjectId: subjectId,
      startedFromMs: startedFromMs,
      startedToMsExclusive: startedToMsExclusive,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SessionFilter &&
        planId == other.planId &&
        subjectId == other.subjectId &&
        fromDay == other.fromDay &&
        toDay == other.toDay;
  }

  @override
  int get hashCode => Object.hash(planId, subjectId, fromDay, toDay);

  @override
  String toString() =>
      'SessionFilter(planId: $planId, subjectId: $subjectId, '
      'fromDay: $fromDay, toDay: $toDay)';

  static DateTime? _dateOnly(DateTime? value) {
    if (value == null) return null;
    return DateTime(value.year, value.month, value.day);
  }
}

/// The instant-level criteria a repository applies (ticket T-33).
///
/// Repositories know nothing about study days, settings or zones: the caller
/// converts a [SessionFilter] with [SessionFilter.toCriteria] first. When
/// [subjectId] is set it wins over [planId].
final class SessionCriteria {
  /// Creates criteria; every field is optional and null means unfiltered.
  const SessionCriteria({
    this.planId,
    this.subjectId,
    this.startedFromMs,
    this.startedToMsExclusive,
  });

  /// The unfiltered criteria: every existing caller keeps its old behaviour.
  static const SessionCriteria none = SessionCriteria();

  /// The selected plan id.
  final String? planId;

  /// The selected subject id; wins over [planId] when set.
  final String? subjectId;

  /// Inclusive lower bound on `sessions.started_at`, or null.
  final int? startedFromMs;

  /// Exclusive upper bound on `sessions.started_at`, or null.
  final int? startedToMsExclusive;

  /// True when no criterion narrows the query.
  bool get isEmpty =>
      planId == null &&
      subjectId == null &&
      startedFromMs == null &&
      startedToMsExclusive == null;

  @override
  bool operator ==(Object other) {
    return other is SessionCriteria &&
        planId == other.planId &&
        subjectId == other.subjectId &&
        startedFromMs == other.startedFromMs &&
        startedToMsExclusive == other.startedToMsExclusive;
  }

  @override
  int get hashCode => Object.hash(
    planId,
    subjectId,
    startedFromMs,
    startedToMsExclusive,
  );

  @override
  String toString() =>
      'SessionCriteria(planId: $planId, subjectId: $subjectId, '
      'startedFromMs: $startedFromMs, '
      'startedToMsExclusive: $startedToMsExclusive)';
}
