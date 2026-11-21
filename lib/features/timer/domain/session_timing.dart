library;

import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/session_duration.dart';

/// The computed, display-ready timing for an active [Session].
///
/// Every value is derived from stored segments plus the injected `nowMs`;
/// nothing is stored and no running counter is kept (functional spec
/// §8.2). The truth survives app kill because it is recomputed from the
/// database on every tick.
final class SessionTiming {
  const SessionTiming({
    required this.status,
    required this.startedAtMs,
    required this.elapsed,
    required this.pausedTotal,
  });

  /// The session status derived from its segments and `ended_at`.
  final SessionStatus status;

  /// UTC epoch ms of the first segment start (== `session.startedAt` by I4).
  final int startedAtMs;

  /// Active (studied) time only: sum of closed segments plus the open
  /// segment up to `nowMs` while running. Clamped to >= zero.
  final Duration elapsed;

  /// Sum of the gaps between consecutive segments. Excludes any pause still
  /// in progress (the gap after the last closed segment while running).
  final Duration pausedTotal;

  /// True while the session has an open segment.
  bool get isRunning => status == SessionStatus.running;

  /// True while the session is paused (no open segment, not completed).
  bool get isPaused => status == SessionStatus.paused;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SessionTiming &&
        other.status == status &&
        other.startedAtMs == startedAtMs &&
        other.elapsed == elapsed &&
        other.pausedTotal == pausedTotal;
  }

  @override
  int get hashCode => Object.hash(
    status,
    startedAtMs,
    elapsed.inMilliseconds,
    pausedTotal.inMilliseconds,
  );

  @override
  String toString() =>
      'SessionTiming($status, startedAtMs=$startedAtMs, '
      'elapsed=$elapsed, pausedTotal=$pausedTotal)';
}

/// Pure computation of [SessionTiming] from a stored [Session] and `nowMs`.
///
/// Reuses [sessionDuration] for `elapsed`; never reimplements or mutates it.
SessionTiming computeSessionTiming({
  required Session session,
  required int nowMs,
}) {
  final segments = session.segments;
  final Duration elapsed = sessionDuration(segments, nowMs);
  final Duration clampedElapsed = elapsed < Duration.zero
      ? Duration.zero
      : elapsed;
  return SessionTiming(
    status: session.status,
    startedAtMs: session.startedAt,
    elapsed: clampedElapsed,
    pausedTotal: pausedDuration(segments),
  );
}

/// Sum of the gaps between consecutive segments (ordered by start).
///
/// A pause still in progress (the open segment of a running session) is not
/// included. Returns zero for fewer than two segments. Never negative. The
/// input list is not mutated.
Duration pausedDuration(List<Segment> segments) {
  final sorted = <Segment>[...segments]
    ..sort((a, b) => a.startAt.compareTo(b.startAt));
  int totalMs = 0;
  for (int i = 0; i < sorted.length - 1; i++) {
    final prev = sorted[i];
    final next = sorted[i + 1];
    if (prev.endAt == null) continue;
    final int endAt = prev.endAt!;
    final gapMs = next.startAt - endAt;
    if (gapMs > 0) totalMs += gapMs;
  }
  return Duration(milliseconds: totalMs);
}
