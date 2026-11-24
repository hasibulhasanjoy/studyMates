import '../../timer/domain/segment.dart';
import '../../timer/domain/session.dart';
import '../../timer/domain/session_duration.dart';

/// One row of the Log list (ticket T-19).
///
/// A read model: wraps the stored [Session] and its [segments] plus the
/// display data resolved from its plan and subject. Archiving does not hide
/// history, so archived plans and subjects still provide their name and
/// colors here.
///
/// Pure Dart: no Flutter imports, no clock. Durations are derived from the
/// stored timestamps (I5) and are never stored themselves.
final class LogSessionItem {
  /// Creates one log row.
  const LogSessionItem({
    required this.session,
    required this.planName,
    required this.planColorArgb,
    required this.subjectName,
    required this.subjectColorArgb,
  });

  /// The stored session, with its segments.
  final Session session;

  /// The plan name, including archived plans.
  final String planName;

  /// The plan color as an ARGB int.
  final int planColorArgb;

  /// The subject name, or null when the session has no subject.
  final String? subjectName;

  /// The subject's own color override as an ARGB int, or null to inherit.
  final int? subjectColorArgb;

  /// The session id.
  String get id => session.id;

  /// The session's segments, chronologically ordered.
  List<Segment> get segments => session.segments;

  /// True when the row must show the warning badge (decision D2):
  /// the session is not COMPLETED, has no end, has no segments, or its last
  /// segment is still open.
  ///
  /// Corrupt data never throws here; it is simply incomplete.
  bool get isIncomplete {
    if (session.status != SessionStatus.completed) return true;
    if (session.endedAt == null) return true;
    final List<Segment> segments = session.segments;
    if (segments.isEmpty) return true;
    return segments.last.isOpen;
  }

  /// Whether this row adds to its day total (decision D3, FR-EDT-7).
  bool get countsTowardDayTotal => !isIncomplete;

  /// Total studied time derived from the segments (I5).
  ///
  /// A completed, complete session only has closed segments, so the instant
  /// passed to [sessionDuration] cannot affect the result. An incomplete
  /// session never shows a duration and never counts toward a total; its
  /// open segment contributes zero here (decision D4).
  Duration get activeDuration => sessionDuration(session.segments, 0);

  /// True when the session was entered by hand (FR-EDT-3).
  bool get isManual => session.source == SessionSource.manual;

  /// True when the session is flagged for review.
  bool get needsReview => session.needsReview;
}
