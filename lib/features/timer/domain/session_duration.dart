library;

import 'segment.dart';

/// Computed durations from stored timestamps (functional spec §7.2 I5, §8.2).
///
/// Durations are never stored and never typed by the user; they are always
/// derived here from segments and the injected `now`.

/// Total studied time: sum over segments, where a closed segment counts
/// `endAt - startAt` and the single open segment counts up to [nowMs]
/// (clamped at 0 if [nowMs] is before its start).
Duration sessionDuration(List<Segment> segments, int nowMs) {
  int totalMs = 0;
  for (final Segment segment in segments) {
    final int end = segment.effectiveEnd(nowMs);
    final int length = end - segment.startAt;
    if (length > 0) totalMs += length;
  }
  return Duration(milliseconds: totalMs);
}

/// Total paused time: the span from the first segment start to the
/// session's current end (the last segment's `endAt`, or [nowMs] while the
/// last segment is open), minus the studied time (I5). Pauses are the gaps
/// between segments; empty list gives zero.
Duration pausedDuration(List<Segment> segments, int nowMs) {
  if (segments.isEmpty) return Duration.zero;
  final Segment first = segments.first;
  final Segment last = segments.last;

  final int spanEnd = last.effectiveEnd(nowMs);
  final int spanMs = spanEnd - first.startAt;
  if (spanMs <= 0) return Duration.zero;

  final int studiedMs = sessionDuration(segments, nowMs).inMilliseconds;
  final int pausedMs = spanMs - studiedMs;
  return Duration(milliseconds: pausedMs < 0 ? 0 : pausedMs);
}
