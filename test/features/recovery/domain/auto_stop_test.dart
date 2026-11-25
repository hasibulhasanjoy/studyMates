@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/recovery/domain/auto_stop.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

/// Tuesday 10 November 2026, UTC; [day] 11 is the next morning.
int at(int day, int hour, [int minute = 0, int second = 0, int milli = 0]) {
  return DateTime.utc(
    2026,
    11,
    day,
    hour,
    minute,
    second,
    milli,
  ).millisecondsSinceEpoch;
}

const int fourHours = 4;

Segment seg(String id, int startAt, int? endAt) =>
    Segment(id: id, startAt: startAt, endAt: endAt);

Session session({
  SessionStatus status = SessionStatus.running,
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
    createdAt: startedAt,
    updatedAt: startedAt,
    segments: segments,
  );
}

/// The dry-run session: an earlier 40-minute segment, then an open segment
/// that started at 9:00 PM.
Session dryRunSession() => session(
  startedAt: at(10, 20),
  segments: <Segment>[seg('a', at(10, 20), at(10, 20, 40)), seg('b', at(10, 21), null)],
);

void main() {
  group('dry runs', () {
    test('A: closes at open start + 4h on the next morning', () {
      expect(
        autoStopCloseAt(
          session: dryRunSession(),
          nowMs: at(11, 7),
          autoStopHours: fourHours,
        ),
        at(11, 1),
      );
    });

    test('B: exactly at the limit does not stop (strict >)', () {
      expect(
        autoStopCloseAt(
          session: dryRunSession(),
          nowMs: at(11, 1),
          autoStopHours: fourHours,
        ),
        isNull,
      );
    });

    test('C: one millisecond past the limit stops at open start + 4h', () {
      expect(
        autoStopCloseAt(
          session: dryRunSession(),
          nowMs: at(11, 1) + 1,
          autoStopHours: fourHours,
        ),
        at(11, 1),
      );
    });

    test('D: a 12h limit does not stop a 10h open segment', () {
      expect(
        autoStopCloseAt(
          session: dryRunSession(),
          nowMs: at(11, 7),
          autoStopHours: 12,
        ),
        isNull,
      );
    });

    test('E: auto-stop off (0) never stops', () {
      expect(
        autoStopCloseAt(
          session: dryRunSession(),
          nowMs: at(12, 7),
          autoStopHours: 0,
        ),
        isNull,
      );
    });

    test('F: a PAUSED session is never auto-stopped', () {
      final Session paused = session(
        status: SessionStatus.paused,
        startedAt: at(9, 12),
        segments: <Segment>[seg('a', at(9, 12), at(9, 20))],
      );
      expect(
        autoStopCloseAt(
          session: paused,
          nowMs: at(11, 7),
          autoStopHours: fourHours,
        ),
        isNull,
      );
    });

    test('G: a fresh RUNNING session is untouched', () {
      final Session fresh = session(
        startedAt: at(10, 20),
        segments: <Segment>[seg('a', at(10, 20), null)],
      );
      expect(
        autoStopCloseAt(
          session: fresh,
          nowMs: at(10, 20, 10),
          autoStopHours: fourHours,
        ),
        isNull,
      );
    });

    test('H: a 9h open segment with a 4h limit stops at 1:00 AM', () {
      expect(
        autoStopCloseAt(
          session: dryRunSession(),
          nowMs: at(11, 6),
          autoStopHours: fourHours,
        ),
        at(11, 1),
      );
    });
  });

  group('measurement and defensiveness', () {
    test('D2: measures only the open segment, not the session start', () {
      final Session multi = session(
        startedAt: at(10, 8),
        segments: <Segment>[
          seg('a', at(10, 8), at(10, 8, 30)),
          seg('b', at(10, 9), at(10, 9, 30)),
          seg('c', at(10, 10), null),
        ],
      );
      // 5h open with a 4h limit -> 10:00 + 4h = 2:00 PM, not 8:00 AM + 4h.
      expect(
        autoStopCloseAt(session: multi, nowMs: at(10, 15), autoStopHours: 4),
        at(10, 14),
      );
    });

    test('negative limit never stops', () {
      expect(
        autoStopCloseAt(
          session: dryRunSession(),
          nowMs: at(11, 7),
          autoStopHours: -1,
        ),
        isNull,
      );
    });

    test('an open segment starting in the future is ignored', () {
      final Session future = session(
        startedAt: at(11, 8),
        segments: <Segment>[seg('a', at(11, 8), null)],
      );
      expect(
        autoStopCloseAt(
          session: future,
          nowMs: at(11, 7),
          autoStopHours: 1,
        ),
        isNull,
      );
    });

    test('a huge limit cannot overflow and never stops', () {
      for (final int hours in <int>[1 << 52, 1 << 62, 0x7FFFFFFFFFFFFFFF]) {
        expect(
          autoStopCloseAt(
            session: dryRunSession(),
            nowMs: at(11, 7),
            autoStopHours: hours,
          ),
          isNull,
          reason: 'hours=$hours',
        );
      }
    });

    test('the close instant is always strictly before now', () {
      final int? closeAt = autoStopCloseAt(
        session: dryRunSession(),
        nowMs: at(11, 7),
        autoStopHours: 4,
      );
      expect(closeAt, isNotNull);
      expect(closeAt! < at(11, 7), isTrue);
    });

    test('COMPLETED sessions are ignored', () {
      final Session completed = session(
        status: SessionStatus.completed,
        startedAt: at(10, 20),
        endedAt: at(10, 21),
        segments: <Segment>[seg('a', at(10, 20), at(10, 21))],
      );
      expect(
        autoStopCloseAt(
          session: completed,
          nowMs: at(11, 7),
          autoStopHours: 4,
        ),
        isNull,
      );
    });

    test('RUNNING without an open last segment is ignored', () {
      final Session closedLast = session(
        startedAt: at(10, 20),
        segments: <Segment>[seg('a', at(10, 20), at(10, 21))],
      );
      expect(
        autoStopCloseAt(
          session: closedLast,
          nowMs: at(11, 7),
          autoStopHours: 4,
        ),
        isNull,
      );
    });

    test('RUNNING without segments is ignored', () {
      final Session empty = session(
        startedAt: at(10, 20),
        segments: const <Segment>[],
      );
      expect(
        autoStopCloseAt(
          session: empty,
          nowMs: at(11, 7),
          autoStopHours: 4,
        ),
        isNull,
      );
    });

    test('I3: a second open segment anywhere makes the data defensive', () {
      final Session corrupt = session(
        startedAt: at(10, 20),
        segments: <Segment>[seg('a', at(10, 20), null), seg('b', at(10, 21), null)],
      );
      expect(
        autoStopCloseAt(
          session: corrupt,
          nowMs: at(11, 7),
          autoStopHours: 4,
        ),
        isNull,
      );
    });

    test('PAUSED with a corrupt open last segment is ignored by status', () {
      final Session corrupt = session(
        status: SessionStatus.paused,
        startedAt: at(10, 20),
        segments: <Segment>[seg('a', at(10, 20), null)],
      );
      expect(
        autoStopCloseAt(
          session: corrupt,
          nowMs: at(11, 7),
          autoStopHours: 4,
        ),
        isNull,
      );
    });
  });

  group('AutoStopResult', () {
    test('applied carries the id and end instant', () {
      const AutoStopApplied applied = AutoStopApplied(
        sessionId: 's1',
        endedAtMs: 42,
      );
      expect(applied.sessionId, 's1');
      expect(applied.endedAtMs, 42);
      expect(applied, const AutoStopApplied(sessionId: 's1', endedAtMs: 42));
      expect(applied, isNot(const AutoStopNotApplied()));
    });

    test('notApplied is a stable value', () {
      expect(const AutoStopNotApplied(), const AutoStopNotApplied());
    });
  });
}