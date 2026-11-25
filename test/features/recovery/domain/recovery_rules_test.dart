@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/time/minute_precision.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/recovery/domain/recovery_rules.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

/// Tuesday 10 November 2026, UTC.
int at(int day, int hour, [int minute = 0, int second = 0, int ms = 0]) {
  return DateTime.utc(
    2026,
    11,
    day,
    hour,
    minute,
    second,
    ms,
  ).millisecondsSinceEpoch;
}

Segment seg(String id, int start, int? end) =>
    Segment(id: id, startAt: start, endAt: end);

/// The fixed `now`: Wednesday 11 November 2026, 07:00 UTC.
final int now = at(11, 7);

const String kStart = 'start';
const String kPause = 'pause';

RecoveryResult run({
  required SessionStatus status,
  required List<Segment> segments,
  required int endAt,
  int? startedAt,
  int? nowMs,
  List<OccupiedRange> others = const <OccupiedRange>[],
}) {
  return RecoveryRules.plan(
    status: status,
    segments: segments,
    startedAt: startedAt ?? (segments.isEmpty ? at(10, 20) : segments.first.startAt),
    endAt: endAt,
    now: nowMs ?? now,
    others: others,
  );
}

RecoveryPlanned planned(RecoveryResult result) {
  expect(result, isA<RecoveryPlanned>());
  return result as RecoveryPlanned;
}

RecoveryRejected rejected(RecoveryResult result) {
  expect(result, isA<RecoveryRejected>());
  return result as RecoveryRejected;
}

void main() {
  group('PAUSED recovery (§8.5, dry runs 2-5)', () {
    final List<Segment> twoSegments = <Segment>[
      seg('a', at(10, 20), at(10, 20, 40)),
      seg('b', at(10, 21), at(10, 21, 30)),
    ];

    test('the default pause time leaves every segment untouched', () {
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.paused,
          segments: twoSegments,
          endAt: at(10, 21, 30),
        ),
      );

      expect(plan.segments, twoSegments);
      expect(plan.changedSegments, isEmpty);
      expect(plan.droppedSegments, isEmpty);
      expect(plan.endedAt, at(10, 21, 30));
      expect(plan.durationMs, const Duration(minutes: 70).inMilliseconds);
      expect(plan.startedAt, at(10, 20));
    });

    test('a later end extends only the last segment', () {
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.paused,
          segments: twoSegments,
          endAt: at(10, 22),
        ),
      );

      expect(plan.segments, <Segment>[
        twoSegments.first,
        seg('b', at(10, 21), at(10, 22)),
      ]);
      expect(plan.changedSegments, <Segment>[plan.segments.last]);
      expect(plan.droppedSegments, isEmpty);
      expect(plan.endedAt, at(10, 22));
      expect(plan.durationMs, const Duration(minutes: 100).inMilliseconds);
    });

    test('an earlier end trims the last segment', () {
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.paused,
          segments: twoSegments,
          endAt: at(10, 21, 10),
        ),
      );

      expect(plan.segments, <Segment>[
        twoSegments.first,
        seg('b', at(10, 21), at(10, 21, 10)),
      ]);
      expect(plan.changedSegments, <Segment>[plan.segments.last]);
      expect(plan.droppedSegments, isEmpty);
      expect(plan.endedAt, at(10, 21, 10));
      expect(plan.durationMs, const Duration(minutes: 50).inMilliseconds);
    });

    test('an end before the last segment drops it and trims the first', () {
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.paused,
          segments: twoSegments,
          endAt: at(10, 20, 20),
        ),
      );

      expect(plan.segments, <Segment>[
        seg('a', at(10, 20), at(10, 20, 20)),
      ]);
      expect(plan.changedSegments, <Segment>[plan.segments.single]);
      expect(plan.droppedSegments, <Segment>[twoSegments.last]);
      expect(plan.endedAt, at(10, 20, 20));
      expect(plan.durationMs, const Duration(minutes: 20).inMilliseconds);
    });

    test('an end inside a pause keeps the previous end, not the chosen one', () {
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.paused,
          segments: twoSegments,
          endAt: at(10, 20, 50),
        ),
      );

      expect(plan.segments, <Segment>[twoSegments.first]);
      expect(plan.changedSegments, isEmpty);
      expect(plan.droppedSegments, <Segment>[twoSegments.last]);
      expect(plan.endedAt, at(10, 20, 40));
      expect(plan.durationMs, const Duration(minutes: 40).inMilliseconds);
    });

    test('the exact stored pause millisecond is the default end', () {
      final List<Segment> segments = <Segment>[
        seg('a', at(10, 20), at(10, 20, 40, 10, 250)),
      ];
      expect(
        RecoveryRules.defaultEndAt(
          status: SessionStatus.paused,
          segments: segments,
          now: now,
        ),
        at(10, 20, 40, 10, 250),
      );
    });

    test('millisecond values are preserved when extending', () {
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.paused,
          segments: <Segment>[seg('a', at(10, 20), at(10, 20, 40, 10, 250))],
          endAt: at(10, 20, 45, 10, 250),
        ),
      );
      expect(plan.endedAt, at(10, 20, 45, 10, 250));
      expect(
        plan.durationMs,
        const Duration(minutes: 45, seconds: 10, milliseconds: 250)
            .inMilliseconds,
      );
    });
  });

  group('RUNNING recovery (§8.5, dry runs 1, 6, 7, 11)', () {
    test('closes the single open segment at the chosen end', () {
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.running,
          segments: <Segment>[seg('a', at(10, 20), null)],
          endAt: at(10, 22, 30),
        ),
      );

      expect(plan.segments, <Segment>[seg('a', at(10, 20), at(10, 22, 30))]);
      expect(plan.changedSegments, plan.segments);
      expect(plan.droppedSegments, isEmpty);
      expect(plan.endedAt, at(10, 22, 30));
      expect(plan.durationMs, const Duration(hours: 2, minutes: 30).inMilliseconds);
    });

    test('an end after the open start keeps earlier segments intact', () {
      final List<Segment> segments = <Segment>[
        seg('a', at(10, 20), at(10, 20, 40)),
        seg('b', at(10, 21), null),
      ];
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.running,
          segments: segments,
          endAt: at(10, 21, 30),
        ),
      );

      expect(plan.segments, <Segment>[
        segments.first,
        seg('b', at(10, 21), at(10, 21, 30)),
      ]);
      expect(plan.droppedSegments, isEmpty);
      expect(plan.durationMs, const Duration(minutes: 70).inMilliseconds);
    });

    test('an end in the pause before the open segment drops it', () {
      final List<Segment> segments = <Segment>[
        seg('a', at(10, 20), at(10, 20, 40)),
        seg('b', at(10, 21), null),
      ];
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.running,
          segments: segments,
          endAt: at(10, 20, 50),
        ),
      );

      expect(plan.segments, <Segment>[segments.first]);
      expect(plan.changedSegments, isEmpty);
      expect(plan.droppedSegments, <Segment>[segments.last]);
      expect(plan.endedAt, at(10, 20, 40));
      expect(plan.durationMs, const Duration(minutes: 40).inMilliseconds);
    });

    test('an end inside the first segment trims it and drops the open one', () {
      final List<Segment> segments = <Segment>[
        seg('a', at(10, 20), at(10, 20, 40)),
        seg('b', at(10, 21), null),
      ];
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.running,
          segments: segments,
          endAt: at(10, 20, 20),
        ),
      );

      expect(plan.segments, <Segment>[seg('a', at(10, 20), at(10, 20, 20))]);
      expect(plan.changedSegments, plan.segments);
      expect(plan.droppedSegments, <Segment>[segments.last]);
      expect(plan.endedAt, at(10, 20, 20));
      expect(plan.durationMs, const Duration(minutes: 20).inMilliseconds);
    });

    test('an end exactly at the open start drops it and keeps earlier time', () {
      final List<Segment> segments = <Segment>[
        seg('a', at(10, 20), at(10, 20, 40)),
        seg('b', at(10, 21), null),
      ];
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.running,
          segments: segments,
          endAt: at(10, 21),
        ),
      );

      expect(plan.segments, <Segment>[segments.first]);
      expect(plan.droppedSegments, <Segment>[segments.last]);
      expect(plan.endedAt, at(10, 20, 40));
      expect(plan.durationMs, const Duration(minutes: 40).inMilliseconds);
    });

    test('the default running end is now floored to the minute', () {
      final int runningAt = at(11, 7, 0, 42, 900);
      expect(
        RecoveryRules.defaultEndAt(
          status: SessionStatus.running,
          segments: <Segment>[seg('a', at(10, 20), null)],
          now: runningAt,
        ),
        floorToMinuteMs(runningAt),
      );
      expect(
        RecoveryRules.defaultEndAt(
          status: SessionStatus.running,
          segments: <Segment>[seg('a', at(10, 20), null)],
          now: runningAt,
        ),
        at(11, 7),
      );
    });
  });

  group('validation order and messages', () {
    test('a completed session is E_SESSION_NOT_ACTIVE first', () {
      final RecoveryRejected result = rejected(
        run(
          status: SessionStatus.completed,
          segments: <Segment>[seg('a', at(10, 20), at(10, 21))],
          endAt: now + const Duration(hours: 1).inMilliseconds,
        ),
      );
      expect(result.code, ValidationCode.eSessionNotActive);
      expect(result.conflict, isNull);
    });

    test('a future end is E_FUTURE even when it is before the start', () {
      final RecoveryRejected result = rejected(
        run(
          status: SessionStatus.running,
          segments: <Segment>[seg('a', at(10, 20), null)],
          endAt: now + 1,
          startedAt: now + 2,
        ),
      );
      expect(result.code, ValidationCode.eFuture);
    });

    test('an end at or before the start is E_END_BEFORE_START', () {
      for (final int endAt in <int>[at(10, 20), at(10, 19, 59)]) {
        final RecoveryRejected result = rejected(
          run(
            status: SessionStatus.running,
            segments: <Segment>[seg('a', at(10, 20), null)],
            endAt: endAt,
          ),
        );
        expect(result.code, ValidationCode.eEndBeforeStart);
        expect(result.code.template, 'End time must be after start time.');
      }
    });

    test('no segments is E_NO_TIME', () {
      final RecoveryRejected result = rejected(
        run(
          status: SessionStatus.paused,
          segments: const <Segment>[],
          endAt: at(10, 21),
        ),
      );
      expect(result.code, ValidationCode.eNoTime);
    });

    test('endAt exactly now is valid', () {
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.running,
          segments: <Segment>[seg('a', at(10, 20), null)],
          endAt: now,
        ),
      );
      expect(plan.endedAt, now);
    });

    test('a completed range starting exactly at our start overlaps', () {
      final OccupiedRange other = OccupiedRange(
        sessionId: 'other',
        startedAt: at(10, 20),
        endedAt: at(10, 21),
      );
      final RecoveryRejected result = rejected(
        run(
          status: SessionStatus.running,
          segments: <Segment>[seg('a', at(10, 20), null)],
          endAt: at(10, 22),
          others: <OccupiedRange>[other],
        ),
      );
      expect(result.code, ValidationCode.eOverlap);
      expect(result.conflict, other);
    });

    test('touching ranges do not overlap', () {
      final RecoveryPlanned after = planned(
        run(
          status: SessionStatus.running,
          segments: <Segment>[seg('a', at(10, 20), null)],
          endAt: at(10, 22),
          others: <OccupiedRange>[
            OccupiedRange(
              sessionId: 'other',
              startedAt: at(10, 19),
              endedAt: at(10, 20),
            ),
            OccupiedRange(
              sessionId: 'other2',
              startedAt: at(10, 22),
              endedAt: at(10, 23),
            ),
          ],
        ),
      );
      expect(after.endedAt, at(10, 22));
    });

    test('the whole session span overlaps even inside a pause', () {
      final OccupiedRange other = OccupiedRange(
        sessionId: 'other',
        startedAt: at(10, 20, 45),
        endedAt: at(10, 20, 55),
      );
      final RecoveryRejected result = rejected(
        run(
          status: SessionStatus.paused,
          segments: <Segment>[
            seg('a', at(10, 20), at(10, 20, 40)),
            seg('b', at(10, 21), at(10, 21, 30)),
          ],
          endAt: at(10, 21, 30),
          others: <OccupiedRange>[other],
        ),
      );
      expect(result.code, ValidationCode.eOverlap);
      expect(result.conflict, other);
    });

    test('the earliest conflicting session is reported', () {
      final OccupiedRange later = OccupiedRange(
        sessionId: 'z',
        startedAt: at(10, 21, 30),
        endedAt: at(10, 22),
      );
      final OccupiedRange earlier = OccupiedRange(
        sessionId: 'a',
        startedAt: at(10, 20, 30),
        endedAt: at(10, 20, 50),
      );
      final RecoveryRejected result = rejected(
        run(
          status: SessionStatus.running,
          segments: <Segment>[seg('a', at(10, 20), null)],
          endAt: at(10, 22),
          others: <OccupiedRange>[later, earlier],
        ),
      );
      expect(result.conflict, earlier);
    });

    test('a still-active other occupies until now', () {
      final OccupiedRange other = OccupiedRange(
        sessionId: 'other',
        startedAt: at(10, 23),
      );
      final RecoveryRejected result = rejected(
        run(
          status: SessionStatus.running,
          segments: <Segment>[seg('a', at(10, 20), null)],
          endAt: at(10, 23, 30),
          others: <OccupiedRange>[other],
        ),
      );
      expect(result.code, ValidationCode.eOverlap);
      expect(result.conflict, other);
    });
  });

  group('segment bookkeeping', () {
    test('unsorted input is planned in chronological order', () {
      final Segment first = seg('a', at(10, 20), at(10, 20, 40));
      final Segment second = seg('b', at(10, 21), at(10, 21, 30));
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.paused,
          segments: <Segment>[second, first],
          endAt: at(10, 21, 30),
          startedAt: first.startAt,
        ),
      );
      expect(plan.segments, <Segment>[first, second]);
      expect(plan.changedSegments, isEmpty);
    });

    test('many segments are trimmed at the chosen end', () {
      final List<Segment> segments = <Segment>[
        seg('a', at(10, 8), at(10, 8, 30)),
        seg('b', at(10, 9), at(10, 9, 30)),
        seg('c', at(10, 10), at(10, 10, 30)),
        seg('d', at(10, 11), at(10, 11, 30)),
      ];
      final RecoveryPlanned plan = planned(
        run(
          status: SessionStatus.paused,
          segments: segments,
          endAt: at(10, 10, 15),
        ),
      );
      expect(plan.segments, <Segment>[
        segments[0],
        segments[1],
        seg('c', at(10, 10), at(10, 10, 15)),
      ]);
      expect(plan.droppedSegments, <Segment>[segments[3]]);
      expect(plan.changedSegments, <Segment>[plan.segments.last]);
      expect(plan.endedAt, at(10, 10, 15));
      expect(plan.durationMs, const Duration(minutes: 75).inMilliseconds);
    });

    test('a PAUSED session with an open last segment is rejected loudly', () {
      expect(
        () => RecoveryRules.plan(
          status: SessionStatus.paused,
          segments: <Segment>[seg('a', at(10, 20), null)],
          startedAt: at(10, 20),
          endAt: at(10, 21),
          now: now,
          others: const <OccupiedRange>[],
        ),
        throwsStateError,
      );
    });

    test('a RUNNING session without an open last segment is rejected loudly', () {
      expect(
        () => RecoveryRules.plan(
          status: SessionStatus.running,
          segments: <Segment>[seg('a', at(10, 20), at(10, 21))],
          startedAt: at(10, 20),
          endAt: at(10, 22),
          now: now,
          others: const <OccupiedRange>[],
        ),
        throwsStateError,
      );
    });
  });
}