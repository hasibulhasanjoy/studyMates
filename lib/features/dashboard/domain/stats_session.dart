import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

/// One COMPLETED session as the dashboard calculator sees it (ticket T-27).
///
/// This is the stats read model: it carries the denormalised current plan and
/// subject names/colours (so a rename shows up immediately), the session
/// header and every segment. All timestamps are UTC epoch milliseconds.
/// Immutable; [segments] is unmodifiable and chronological.
final class StatsSession {
  /// Creates the read model; [segments] is copied into an unmodifiable list.
  StatsSession({
    required this.id,
    required this.planId,
    required this.planName,
    required this.planColor,
    required this.subjectId,
    required this.subjectName,
    required this.subjectColor,
    required this.startedAtMs,
    required this.endedAtMs,
    required this.note,
    required this.source,
    required this.needsReview,
    required List<Segment> segments,
  }) : segments = List<Segment>.unmodifiable(segments);

  /// Session id (UUID v4).
  final String id;

  /// Parent plan id.
  final String planId;

  /// Plan name at read time.
  final String planName;

  /// Plan colour as an ARGB int.
  final int planColor;

  /// Subject id, or null for the No subject bucket.
  final String? subjectId;

  /// Subject name at read time, or null when there is no subject.
  final String? subjectName;

  /// Subject colour as an ARGB int, or null to inherit the plan colour.
  final int? subjectColor;

  /// UTC epoch milliseconds of the session start (equals the first segment
  /// start).
  final int startedAtMs;

  /// UTC epoch milliseconds of the session end; COMPLETED sessions always
  /// have one.
  final int endedAtMs;

  /// Optional session note.
  final String? note;

  /// Where the session came from (timer or manual).
  final SessionSource source;

  /// True when the session was auto-stopped or otherwise flagged for review.
  final bool needsReview;

  /// Chronological segments. Unmodifiable.
  final List<Segment> segments;

  /// Studied time: the sum of `endAt - startAt` over closed segments (I5).
  ///
  /// An open segment inside a COMPLETED session is corrupt data: it
  /// contributes 0 and never uses "now" — this getter has no clock.
  int get durationMs {
    int total = 0;
    for (final Segment segment in segments) {
      final int? end = segment.endAt;
      if (end == null) continue;
      final int length = end - segment.startAt;
      if (length > 0) total += length;
    }
    return total;
  }

  @override
  bool operator ==(Object other) {
    if (other is! StatsSession) return false;
    if (identical(this, other)) return true;
    if (id != other.id ||
        planId != other.planId ||
        planName != other.planName ||
        planColor != other.planColor ||
        subjectId != other.subjectId ||
        subjectName != other.subjectName ||
        subjectColor != other.subjectColor ||
        startedAtMs != other.startedAtMs ||
        endedAtMs != other.endedAtMs ||
        note != other.note ||
        source != other.source ||
        needsReview != other.needsReview ||
        segments.length != other.segments.length) {
      return false;
    }
    for (int i = 0; i < segments.length; i++) {
      if (segments[i] != other.segments[i]) return false;
    }
    return true;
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
    note,
    source,
    needsReview,
    Object.hashAll(segments),
  );

  @override
  String toString() =>
      'StatsSession($id, $planName / ${subjectName ?? 'No subject'}, '
      '$startedAtMs..$endedAtMs, ${segments.length} segments)';
}
