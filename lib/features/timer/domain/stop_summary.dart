import 'segment.dart';
import 'session_duration.dart';

final class StopSummaryData {
  const StopSummaryData({
    required this.startedAtMs,
    required this.endedAtMs,
    required this.activeDuration,
    required this.pausedDuration,
    required this.isShort,
    required this.stopAtMs,
  });

  final int startedAtMs;
  final int endedAtMs;
  final Duration activeDuration;
  final Duration pausedDuration;
  final bool isShort;
  final int stopAtMs;
}

StopSummaryData buildStopSummary({
  required List<Segment> segments,
  required int stopAtMs,
  required int minSessionSeconds,
}) {
  if (segments.isEmpty) {
    throw ArgumentError.value(segments, 'segments', 'Must not be empty.');
  }
  final startedAtMs = segments.first.startAt;
  final last = segments.last;
  final endedAtMs = last.isOpen ? stopAtMs : last.endAt!;
  final activeDuration = sessionDuration(segments, stopAtMs);
  final spanMs = endedAtMs - startedAtMs;
  final pausedMs = spanMs - activeDuration.inMilliseconds;
  return StopSummaryData(
    startedAtMs: startedAtMs,
    endedAtMs: endedAtMs,
    activeDuration: activeDuration,
    pausedDuration: Duration(milliseconds: pausedMs > 0 ? pausedMs : 0),
    isShort: activeDuration < Duration(seconds: minSessionSeconds),
    stopAtMs: stopAtMs,
  );
}

Duration pausedSoFar(List<Segment> segments, int nowMs) {
  if (segments.isEmpty) return Duration.zero;
  final spanMs = nowMs - segments.first.startAt;
  final activeMs = sessionDuration(segments, nowMs).inMilliseconds;
  final pausedMs = spanMs - activeMs;
  return Duration(milliseconds: pausedMs > 0 ? pausedMs : 0);
}
