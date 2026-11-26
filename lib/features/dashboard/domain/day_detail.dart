import 'package:intl/intl.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';

import '../../plans/domain/subject_color.dart';
import 'stats_breakdown.dart';
import 'stats_calculator.dart';
import 'stats_range.dart';
import 'stats_result.dart';
import 'stats_session.dart';

/// The date header of the Day Detail screen (decision D19).
///
/// `Wed, 11 Nov 2026`. Built from local date components, so no time zone or
/// daylight-saving rule can move the label by a day.
String formatDayDetailDate(DateOnly date) {
  return DateFormat('EEE, d MMM yyyy').format(
    DateTime(date.year, date.month, date.day),
  );
}

/// The ISO study-date key used by the Day Detail route and provider (D6).
///
/// A [DateTime] may carry a time and a zone; only its calendar fields are
/// used, so the same study date always produces the same key.
String dayDetailDateKey(DateTime date) {
  return DateOnly(date.year, date.month, date.day).toString();
}

final RegExp _dateKeyPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// Parses an ISO date key (`yyyy-MM-dd`), or returns null when invalid.
///
/// Impossible dates (2026-02-30), wrong shapes and empty strings are rejected.
DateOnly? tryParseStudyDateKey(String key) {
  final RegExpMatch? match = _dateKeyPattern.firstMatch(key);
  if (match == null) return null;
  final int? year = int.tryParse(match.group(1)!);
  final int? month = int.tryParse(match.group(2)!);
  final int? day = int.tryParse(match.group(3)!);
  if (year == null || month == null || day == null) return null;
  if (year < 1 || month < 1 || month > 12 || day < 1 || day > 31) return null;
  final DateTime checked = DateTime.utc(year, month, day);
  if (checked.year != year || checked.month != month || checked.day != day) {
    return null;
  }
  return DateOnly(year, month, day);
}

/// Parses [key], falling back to [fallback] instead of throwing (D6).
DateOnly parseStudyDateKey(String key, {required DateOnly fallback}) {
  return tryParseStudyDateKey(key) ?? fallback;
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// One coloured segment of the Day Detail stacked bar (decision D7).
///
/// The grouping key is `(planId, subjectId)`: the same subject name in two
/// plans stays two segments (FR-SUB-3), and the no-subject bucket is its own
/// segment.
final class DayBarSegment {
  /// Creates a segment.
  const DayBarSegment({
    required this.planId,
    required this.subjectId,
    required this.label,
    required this.planName,
    required this.planColor,
    required this.subjectColor,
    required this.total,
  });

  /// Parent plan id.
  final String planId;

  /// Subject id, or null for the no-subject bucket.
  final String? subjectId;

  /// Display label: the subject name, or [kNoSubjectLabel].
  final String label;

  /// Plan name at read time.
  final String planName;

  /// Plan colour as an ARGB int.
  final int planColor;

  /// Subject colour override as an ARGB int, or null to inherit.
  final int? subjectColor;

  /// Studied time in this segment.
  final Duration total;

  /// Dot/segment colour: the plan colour for the no-subject bucket, the
  /// resolved subject colour otherwise (D7).
  int get colorArgb => subjectId == null
      ? planColor
      : subjectDisplayColor(planColor, subjectColor);

  @override
  bool operator ==(Object other) =>
      other is DayBarSegment &&
      planId == other.planId &&
      subjectId == other.subjectId &&
      label == other.label &&
      planName == other.planName &&
      planColor == other.planColor &&
      subjectColor == other.subjectColor &&
      total == other.total;

  @override
  int get hashCode => Object.hash(
    planId,
    subjectId,
    label,
    planName,
    planColor,
    subjectColor,
    total,
  );

  @override
  String toString() =>
      'DayBarSegment($planName / $label, ${total.inMinutes}m)';
}

/// Everything the Day view session list and the Day Detail screen show.
///
/// Pure read model: built once per query emission from the T-27 calculator, so
/// the Stats Day view and Day Detail can never disagree (D16).
final class DayDetail {
  /// Creates a day; [sessions] and [barSegments] are copied unmodifiable.
  DayDetail({
    required this.studyDate,
    required this.total,
    required this.sessionCount,
    required List<DaySessionEntry> sessions,
    required List<DayBarSegment> barSegments,
  }) : sessions = List<DaySessionEntry>.unmodifiable(sessions),
       barSegments = List<DayBarSegment>.unmodifiable(barSegments);

  /// An empty day for [studyDate].
  factory DayDetail.empty(DateOnly studyDate) {
    return DayDetail(
      studyDate: studyDate,
      total: Duration.zero,
      sessionCount: 0,
      sessions: const <DaySessionEntry>[],
      barSegments: const <DayBarSegment>[],
    );
  }

  /// The study date this detail belongs to (date-only, never an instant).
  final DateOnly studyDate;

  /// Sum of the day's active session durations.
  final Duration total;

  /// Number of COMPLETED sessions attributed to the day.
  final int sessionCount;

  /// Sessions sorted by `started_at`, then id (D2).
  final List<DaySessionEntry> sessions;

  /// Stacked-bar segments sorted by time, descending (D7).
  final List<DayBarSegment> barSegments;

  /// True when the day has no session.
  bool get isEmpty => sessionCount == 0;

  @override
  bool operator ==(Object other) =>
      other is DayDetail &&
      studyDate == other.studyDate &&
      total == other.total &&
      sessionCount == other.sessionCount &&
      _listEquals(sessions, other.sessions) &&
      _listEquals(barSegments, other.barSegments);

  @override
  int get hashCode => Object.hash(
    studyDate,
    total,
    sessionCount,
    Object.hashAll(sessions),
    Object.hashAll(barSegments),
  );

  @override
  String toString() =>
      'DayDetail($studyDate, $sessionCount sessions, '
      '${total.inMinutes}m, ${barSegments.length} segments)';
}

/// Turns already-queried COMPLETED sessions into one study day's read model.
///
/// The calculation is delegated to [StatsCalculator] over a single-day window:
/// day attribution, duration (I5), total and `continuesPastDayEnd` are
/// therefore computed exactly as the Stats screen computes them (D16). The
/// repository only ever supplies COMPLETED sessions, so no active session can
/// enter here (FR-EDT-7, FR-DSH-11).
abstract final class DayDetailBuilder {
  /// Builds the detail for [studyDate] under [dayStartMinutes] in [zone].
  static DayDetail build({
    required DateOnly studyDate,
    required List<StatsSession> sessions,
    required int dayStartMinutes,
    required ZoneRules zone,
  }) {
    final StatsRangeWindow window = StatsRangeResolver.resolve(
      kind: StatsRangeKind.day,
      selectedDate: studyDate,
      dayStartMinutes: dayStartMinutes,
      zone: zone,
    );
    final StatsResult result = StatsCalculator.calculate(
      window: window,
      sessions: sessions,
      dayStartMinutes: dayStartMinutes,
      zone: zone,
    );
    final DayStats day = result.days.single;

    // The calculator already sorts, but keep the contract explicit and local.
    final List<DaySessionEntry> ordered = List<DaySessionEntry>.of(day.sessions)
      ..sort(_compareSessions);

    final List<DayBarSegment> segments = <DayBarSegment>[
      for (final PlanTotal plan in result.plans)
        for (final SubjectTotal subject in plan.subjects)
          if (subject.totalMs > 0)
            DayBarSegment(
              planId: plan.planId,
              subjectId: subject.subjectId,
              label: subject.subjectName ?? kNoSubjectLabel,
              planName: plan.planName,
              planColor: plan.planColor,
              subjectColor: subject.subjectColor,
              total: Duration(milliseconds: subject.totalMs),
            ),
    ]..sort(_compareSegments);

    return DayDetail(
      studyDate: studyDate,
      total: Duration(milliseconds: result.totalMs),
      sessionCount: result.sessionCount,
      sessions: ordered,
      barSegments: segments,
    );
  }

  static int _compareSessions(DaySessionEntry a, DaySessionEntry b) {
    final int byStart = a.startedAtMs.compareTo(b.startedAtMs);
    if (byStart != 0) return byStart;
    return a.id.compareTo(b.id);
  }

  static int _compareSegments(DayBarSegment a, DayBarSegment b) {
    final int byTotal = b.total.inMilliseconds.compareTo(
      a.total.inMilliseconds,
    );
    if (byTotal != 0) return byTotal;
    final int byLabel = a.label.toLowerCase().compareTo(b.label.toLowerCase());
    if (byLabel != 0) return byLabel;
    final int byPlan = a.planName.toLowerCase().compareTo(
      b.planName.toLowerCase(),
    );
    if (byPlan != 0) return byPlan;
    final int byPlanId = a.planId.compareTo(b.planId);
    if (byPlanId != 0) return byPlanId;
    return (a.subjectId ?? '').compareTo(b.subjectId ?? '');
  }
}
