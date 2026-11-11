library;

import 'session.dart';
import 'segment.dart';

/// Derives the [SessionStatus] of a session from its segments and
/// `ended_at` (functional spec §7.2 I3, I4).

/// A domain invariant (functional spec §7.2) was violated by the given data.
class InvariantViolation implements Exception {
  const InvariantViolation(this.message);

  final String message;

  @override
  String toString() => 'InvariantViolation: $message';
}

/// Derives the session status (I3):
///
/// - `endedAt == null`, exactly one open segment and it is last → RUNNING.
/// - `endedAt == null`, no open segment, at least one segment → PAUSED.
/// - `endedAt != null`, no open segment, `endedAt == last.endAt` → COMPLETED.
///
/// Anything else throws [InvariantViolation] (empty list, an open segment
/// that is not last, an open segment with `endedAt` set, or a completed
/// session whose `endedAt` differs from the last segment's end).
SessionStatus deriveSessionState(List<Segment> segments, int? endedAt) {
  if (segments.isEmpty) {
    throw const InvariantViolation(
        'A session must have at least one segment.');
  }

  final Segment last = segments.last;
  final int openCount =
      segments.where((Segment s) => s.isOpen).length;

  if (endedAt != null) {
    if (openCount > 0) {
      throw const InvariantViolation(
          'A completed or paused session cannot have an open segment.');
    }
    if (last.endAt != endedAt) {
      throw const InvariantViolation(
          'ended_at must equal the end of the last segment (I4).');
    }
    return SessionStatus.completed;
  }

  if (openCount == 1) {
    if (!last.isOpen) {
      throw const InvariantViolation(
          'The open segment must be the last segment (I3).');
    }
    return SessionStatus.running;
  }
  if (openCount > 1) {
    throw const InvariantViolation(
        'At most one segment may be open (I3).');
  }
  // endedAt == null and no open segment.
  return SessionStatus.paused;
}
