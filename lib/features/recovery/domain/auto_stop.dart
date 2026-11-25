import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

/// Pure auto-stop rule (functional spec §8.3, FR-EDT-10, ticket T-26).
///
/// Auto-stop completes a RUNNING session whose open segment has been running
/// longer than `auto_stop_hours`, closing that segment at
/// `open.start_at + limit`. Time is measured from the open segment, never from
/// the session start, so earlier pauses are ignored (D2). PAUSED and
/// COMPLETED sessions are never auto-stopped (D4).
///
/// Pure Dart: no Flutter, no database, no clock. `nowMs` is always a parameter
/// and every instant is UTC epoch milliseconds.
const int _millisecondsPerHour = 3600000;

/// The instant to close the open segment at, or null when [session] must not
/// be auto-stopped.
///
/// Null when auto-stop is off (D5), the status is not RUNNING (D4), there is
/// no open segment (I3), the open segment is not older than the limit (D1, the
/// comparison is strictly greater-than), the open segment starts in the future
/// (defensive), or the millisecond multiplication would overflow (a limit that
/// large can never be reached). Never throws.
int? autoStopCloseAt({
  required Session session,
  required int nowMs,
  required int autoStopHours,
}) {
  if (autoStopHours <= 0) return null;
  if (session.status != SessionStatus.running) return null;
  if (session.segments.isEmpty) return null;

  final Segment open = session.segments.last;
  if (!open.isOpen) return null;
  // I3: a RUNNING session has exactly one open segment and it is the last.
  for (int i = 0; i < session.segments.length - 1; i++) {
    if (session.segments[i].isOpen) return null;
  }

  // D2: the running stretch, not the session start. A start in the future is
  // corrupt and must never be auto-stopped.
  final int ageMs = nowMs - open.startAt;
  if (ageMs <= 0) return null;

  // An age can never exceed this, so returning null here is exact and avoids
  // overflowing `autoStopHours * 3_600_000`.
  const int maxHours = 0x7FFFFFFFFFFFFFFF ~/ _millisecondsPerHour;
  if (autoStopHours > maxHours) return null;

  final int limitMs = autoStopHours * _millisecondsPerHour;
  // D1: exactly at the limit is not expired.
  if (ageMs <= limitMs) return null;

  // D3: always in the past (ageMs > limitMs), so no future time and no new
  // overlap are possible. Exact milliseconds, no rounding.
  return open.startAt + limitMs;
}

/// Outcome of a repository auto-stop attempt.
sealed class AutoStopResult {
  const AutoStopResult();
}

/// Nothing was changed: auto-stop is off, no session is active, the session
/// is not RUNNING or the limit has not been exceeded.
final class AutoStopNotApplied extends AutoStopResult {
  const AutoStopNotApplied();

  @override
  bool operator ==(Object other) => other is AutoStopNotApplied;

  @override
  int get hashCode => (AutoStopNotApplied).hashCode;

  @override
  String toString() => 'AutoStopNotApplied()';
}

/// The session [sessionId] was completed at [endedAtMs].
final class AutoStopApplied extends AutoStopResult {
  const AutoStopApplied({required this.sessionId, required this.endedAtMs});

  /// Id of the completed session.
  final String sessionId;

  /// The instant the session ended, equal to the last segment's end (I4).
  final int endedAtMs;

  @override
  bool operator ==(Object other) =>
      other is AutoStopApplied &&
      sessionId == other.sessionId &&
      endedAtMs == other.endedAtMs;

  @override
  int get hashCode => Object.hash(sessionId, endedAtMs);

  @override
  String toString() => 'AutoStopApplied($sessionId, endedAt: $endedAtMs)';
}