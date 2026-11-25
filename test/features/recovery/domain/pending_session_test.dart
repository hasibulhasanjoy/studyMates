import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/recovery/domain/pending_session.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

const int _hour = 3600000;

Segment seg(String id, int startAt, int? endAt) =>
    Segment(id: id, startAt: startAt, endAt: endAt);

Session session({
  required SessionStatus status,
  required List<Segment> segments,
  int startedAt = 0,
}) {
  return Session(
    id: 's1',
    planId: 'p1',
    subjectId: null,
    startedAt: startedAt,
    endedAt: status == SessionStatus.completed ? segments.last.endAt : null,
    status: status,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: 0,
    updatedAt: 0,
    segments: segments,
  );
}

Session runningFrom(int startAt) => session(
  status: SessionStatus.running,
  segments: <Segment>[seg('g1', startAt, null)],
);

void main() {
  group('isPending — RUNNING', () {
    test('exactly at the threshold is not pending (strictly greater)', () {
      final Session s = runningFrom(0);
      expect(isPending(s, 8 * _hour, 8), isFalse);
    });

    test('one millisecond past the threshold is pending', () {
      final Session s = runningFrom(0);
      expect(isPending(s, 8 * _hour + 1, 8), isTrue);
    });

    test('a recent open segment is not pending', () {
      final Session s = runningFrom(0);
      expect(isPending(s, 1 * _hour, 8), isFalse);
    });

    test('after resume, closed segments before the open one are ignored', () {
      final Session s = session(
        status: SessionStatus.running,
        segments: <Segment>[seg('g1', 0, 1 * _hour), seg('g2', 10 * _hour, null)],
      );
      expect(pendingReferenceMs(s), 10 * _hour);
      expect(isPending(s, 17 * _hour, 8), isFalse);
    });

    test('after resume, the open segment can still pass the threshold', () {
      final Session s = session(
        status: SessionStatus.running,
        segments: <Segment>[seg('g1', 0, 1 * _hour), seg('g2', 10 * _hour, null)],
      );
      expect(isPending(s, 18 * _hour + 1, 8), isTrue);
    });

    test('a running session without an open segment never throws', () {
      final Session s = session(
        status: SessionStatus.running,
        segments: <Segment>[seg('g1', 0, 1 * _hour)],
      );
      expect(pendingReferenceMs(s), isNull);
      expect(isPending(s, 100 * _hour, 8), isFalse);
    });

    test('a clock earlier than the open start is not pending', () {
      final Session s = runningFrom(10 * _hour);
      expect(isPending(s, 5 * _hour, 8), isFalse);
    });
  });

  group('isPending — PAUSED', () {
    test('exactly at the threshold is not pending', () {
      final Session s = session(
        status: SessionStatus.paused,
        segments: <Segment>[seg('g1', 0, 2 * _hour)],
      );
      expect(pendingReferenceMs(s), 2 * _hour);
      expect(isPending(s, 10 * _hour, 8), isFalse);
    });

    test('one millisecond past the threshold is pending', () {
      final Session s = session(
        status: SessionStatus.paused,
        segments: <Segment>[seg('g1', 0, 2 * _hour)],
      );
      expect(isPending(s, 10 * _hour + 1, 8), isTrue);
    });

    test('several segments use the last end', () {
      final Session s = session(
        status: SessionStatus.paused,
        segments: <Segment>[
          seg('g1', 0, 1 * _hour),
          seg('g2', 2 * _hour, 3 * _hour),
        ],
      );
      expect(pendingReferenceMs(s), 3 * _hour);
      expect(isPending(s, 11 * _hour, 8), isFalse);
      expect(isPending(s, 11 * _hour + 1, 8), isTrue);
    });

    test('a paused session with an open last segment never throws', () {
      final Session s = session(
        status: SessionStatus.paused,
        segments: <Segment>[seg('g1', 0, null)],
      );
      expect(pendingReferenceMs(s), isNull);
      expect(isPending(s, 100 * _hour, 8), isFalse);
    });
  });

  group('isPending — other cases', () {
    test('a completed session is never pending', () {
      final Session s = session(
        status: SessionStatus.completed,
        segments: <Segment>[seg('g1', 0, 1 * _hour)],
      );
      expect(pendingReferenceMs(s), isNull);
      expect(isPending(s, 100 * _hour, 8), isFalse);
    });

    test('a session without segments never throws', () {
      final Session s = session(
        status: SessionStatus.running,
        segments: const <Segment>[],
      );
      expect(pendingReferenceMs(s), isNull);
      expect(isPending(s, 100 * _hour, 8), isFalse);
    });

    test('the threshold changes the result', () {
      final Session s = runningFrom(0);
      expect(isPending(s, 5 * _hour, 4), isTrue);
      expect(isPending(s, 5 * _hour, 8), isFalse);
    });

    test('a zero threshold makes any positive age pending', () {
      final Session s = runningFrom(0);
      expect(isPending(s, 1, 0), isTrue);
      expect(isPending(s, 0, 0), isFalse);
    });

    test('the §8.5 dry run: 8:00 PM to 7:00 AM is pending, 3:00 AM is not',
        () {
      final int startAt =
          DateTime.utc(2026, 11, 10, 20).millisecondsSinceEpoch;
      final Session s = runningFrom(startAt);
      final int sevenAm =
          DateTime.utc(2026, 11, 11, 7).millisecondsSinceEpoch;
      final int threeAm =
          DateTime.utc(2026, 11, 11, 3).millisecondsSinceEpoch;
      expect(isPending(s, sevenAm, 8), isTrue);
      expect(isPending(s, threeAm, 8), isFalse);
    });
  });

  group('pendingReferenceMs', () {
    test('RUNNING returns the open segment start', () {
      final Session s = session(
        status: SessionStatus.running,
        segments: <Segment>[seg('g1', 0, 1 * _hour), seg('g2', 10 * _hour, null)],
      );
      expect(pendingReferenceMs(s), 10 * _hour);
    });

    test('PAUSED returns the last segment end', () {
      final Session s = session(
        status: SessionStatus.paused,
        segments: <Segment>[seg('g1', 0, 2 * _hour)],
      );
      expect(pendingReferenceMs(s), 2 * _hour);
    });

    test('COMPLETED returns null', () {
      final Session s = session(
        status: SessionStatus.completed,
        segments: <Segment>[seg('g1', 0, 1 * _hour)],
      );
      expect(pendingReferenceMs(s), isNull);
    });
  });
}
