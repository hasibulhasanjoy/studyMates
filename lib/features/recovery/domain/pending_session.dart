import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

/// Pending (unfinished) session detection (functional spec §8.4, ticket T-24).
///
/// Pure Dart: no Flutter, no database, no clock. `nowMs` is always a
/// parameter. All instants are UTC epoch milliseconds.
const int _millisecondsPerHour = 3600000;

/// The instant the pending age is measured from, or null when the session
/// can never be pending:
///
/// - RUNNING: the start of the open (last) segment. Closed segments before it
///   are ignored (D4).
/// - PAUSED: the end of the last segment (the pause time).
/// - COMPLETED: always null.
/// - Corrupt data (no segments, RUNNING without an open last segment, PAUSED
///   with an open last segment): null, never a throw (D3).
int? pendingReferenceMs(Session session) {
  if (session.status == SessionStatus.completed) return null;
  if (session.segments.isEmpty) return null;

  final Segment last = session.segments.last;
  switch (session.status) {
    case SessionStatus.running:
      return last.isOpen ? last.startAt : null;
    case SessionStatus.paused:
      return last.endAt;
    case SessionStatus.completed:
      return null;
  }
}

/// Whether [session] has been left unfinished for longer than
/// [thresholdHours] (functional spec §8.4).
///
/// The comparison is strictly greater-than: exactly at the threshold is NOT
/// pending (D2). Invalid or defensive cases return false and never throw
/// (D3).
bool isPending(Session session, int nowMs, int thresholdHours) {
  final int? referenceMs = pendingReferenceMs(session);
  if (referenceMs == null) return false;
  if (nowMs <= referenceMs) return false;
  return nowMs - referenceMs > thresholdHours * _millisecondsPerHour;
}
