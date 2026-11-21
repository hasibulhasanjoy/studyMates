import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/session_timing.dart';

int utcMs(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 11, 10, hour, minute, second).millisecondsSinceEpoch;

Segment seg(String id, int start, int? end) =>
    Segment(id: id, startAt: start, endAt: end);

Session makeSession({
  required SessionStatus status,
  required int startedAt,
  int? endedAt,
  required List<Segment> segments,
}) {
  return Session(
    id: 's1',
    planId: 'p1',
    subjectId: null,
    startedAt: startedAt,
    endedAt: endedAt,
    status: status,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: 0,
    updatedAt: 0,
    segments: segments,
  );
}

void main() {
  group('computeSessionTiming', () {
    test('running, one open segment started 10 min before now: elapsed 10m, paused 0', () {
      final now = utcMs(10, 0);
      final start = utcMs(9, 50);
      final s = makeSession(
        status: SessionStatus.running,
        startedAt: start,
        segments: [seg('g1', start, null)],
      );
      final t = computeSessionTiming(session: s, nowMs: now);
      expect(t.elapsed, const Duration(minutes: 10));
      expect(t.pausedTotal, Duration.zero);
      expect(t.isRunning, isTrue);
      expect(t.isPaused, isFalse);
    });

    test('UI 100-minute example: elapsed 100m, pausedTotal 35m', () {
      // Segments 8:00-8:40, 9:00-9:30, 9:45-open; now = 10:15.
      final now = utcMs(10, 15);
      final s = makeSession(
        status: SessionStatus.running,
        startedAt: utcMs(8, 0),
        segments: [
          seg('g1', utcMs(8, 0), utcMs(8, 40)),
          seg('g2', utcMs(9, 0), utcMs(9, 30)),
          seg('g3', utcMs(9, 45), null),
        ],
      );
      final t = computeSessionTiming(session: s, nowMs: now);
      expect(t.elapsed, const Duration(minutes: 100));
      expect(t.pausedTotal, const Duration(minutes: 35));
    });

    test('now moves forward 5 min: elapsed grows by 5m, paused unchanged', () {
      final segments = [
        seg('g1', utcMs(8, 0), utcMs(8, 40)),
        seg('g2', utcMs(9, 0), utcMs(9, 30)),
        seg('g3', utcMs(9, 45), null),
      ];
      final s = makeSession(
        status: SessionStatus.running,
        startedAt: utcMs(8, 0),
        segments: segments,
      );
      final t1 = computeSessionTiming(session: s, nowMs: utcMs(10, 15));
      final t2 = computeSessionTiming(session: s, nowMs: utcMs(10, 20));
      expect(t2.elapsed, t1.elapsed + const Duration(minutes: 5));
      expect(t2.pausedTotal, t1.pausedTotal);
    });

    test('paused: elapsed frozen for any now; in-progress pause excluded', () {
      // Last segment closed at 9:30; pause still in progress at now = 10:00.
      final s = makeSession(
        status: SessionStatus.paused,
        startedAt: utcMs(8, 0),
        endedAt: null,
        segments: [
          seg('g1', utcMs(8, 0), utcMs(8, 40)),
          seg('g2', utcMs(9, 0), utcMs(9, 30)),
        ],
      );
      final tEarly = computeSessionTiming(session: s, nowMs: utcMs(9, 31));
      final tLate = computeSessionTiming(session: s, nowMs: utcMs(11, 0));
      expect(tEarly.elapsed, const Duration(minutes: 70));
      expect(tLate.elapsed, const Duration(minutes: 70));
      // Only the 20m gap between segments; nothing after the last closed one.
      expect(tEarly.pausedTotal, const Duration(minutes: 20));
      expect(tLate.pausedTotal, const Duration(minutes: 20));
      expect(tEarly.isPaused, isTrue);
    });

    test('single closed segment: elapsed = its length, paused 0', () {
      final s = makeSession(
        status: SessionStatus.paused,
        startedAt: utcMs(8, 0),
        segments: [seg('g1', utcMs(8, 0), utcMs(9, 0))],
      );
      final t = computeSessionTiming(session: s, nowMs: utcMs(10, 0));
      expect(t.elapsed, const Duration(hours: 1));
      expect(t.pausedTotal, Duration.zero);
    });

    test('open segment starts exactly at now: elapsed 0', () {
      final now = utcMs(9, 0);
      final s = makeSession(
        status: SessionStatus.running,
        startedAt: now,
        segments: [seg('g1', now, null)],
      );
      final t = computeSessionTiming(session: s, nowMs: now);
      expect(t.elapsed, Duration.zero);
    });

    test('now earlier than open segment start: elapsed clamped to 0', () {
      final s = makeSession(
        status: SessionStatus.running,
        startedAt: utcMs(9, 0),
        segments: [seg('g1', utcMs(9, 0), null)],
      );
      final t = computeSessionTiming(session: s, nowMs: utcMs(8, 0));
      expect(t.elapsed, Duration.zero);
      expect(t.pausedTotal, Duration.zero);
    });

    test('empty segment list: zeros', () {
      final s = makeSession(
        status: SessionStatus.paused,
        startedAt: utcMs(8, 0),
        segments: const [],
      );
      final t = computeSessionTiming(session: s, nowMs: utcMs(10, 0));
      expect(t.elapsed, Duration.zero);
      expect(t.pausedTotal, Duration.zero);
    });

    test('unsorted input handled same as sorted, input not mutated', () {
      final now = utcMs(10, 15);
      final unsorted = [
        seg('g3', utcMs(9, 45), null),
        seg('g1', utcMs(8, 0), utcMs(8, 40)),
        seg('g2', utcMs(9, 0), utcMs(9, 30)),
      ];
      final sorted = [
        seg('g1', utcMs(8, 0), utcMs(8, 40)),
        seg('g2', utcMs(9, 0), utcMs(9, 30)),
        seg('g3', utcMs(9, 45), null),
      ];
      final sUnsorted = makeSession(
        status: SessionStatus.running,
        startedAt: utcMs(8, 0),
        segments: unsorted,
      );
      final sSorted = makeSession(
        status: SessionStatus.running,
        startedAt: utcMs(8, 0),
        segments: sorted,
      );
      final tUnsorted = computeSessionTiming(session: sUnsorted, nowMs: now);
      final tSorted = computeSessionTiming(session: sSorted, nowMs: now);
      expect(tUnsorted.elapsed, tSorted.elapsed);
      expect(tUnsorted.pausedTotal, tSorted.pausedTotal);
      // Input not mutated: order preserved.
      expect(unsorted.map((e) => e.id), ['g3', 'g1', 'g2']);
    });
  });

  group('SessionTiming equality', () {
    test('equal instances are equal and hash alike', () {
      final a = const SessionTiming(
        status: SessionStatus.running,
        startedAtMs: 1000,
        elapsed: Duration(minutes: 5),
        pausedTotal: Duration(minutes: 2),
      );
      final b = const SessionTiming(
        status: SessionStatus.running,
        startedAtMs: 1000,
        elapsed: Duration(minutes: 5),
        pausedTotal: Duration(minutes: 2),
      );
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('different elapsed is not equal', () {
      final a = const SessionTiming(
        status: SessionStatus.running,
        startedAtMs: 1000,
        elapsed: Duration(minutes: 5),
        pausedTotal: Duration(minutes: 2),
      );
      final b = const SessionTiming(
        status: SessionStatus.running,
        startedAtMs: 1000,
        elapsed: Duration(minutes: 6),
        pausedTotal: Duration(minutes: 2),
      );
      expect(a, isNot(equals(b)));
    });
  });
}
