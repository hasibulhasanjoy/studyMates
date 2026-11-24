@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

SessionSnapshot snapshot({
  String id = 'session-1',
  String planId = 'plan-1',
  String? subjectId = 'subject-1',
  int startedAt = 100,
  int? endedAt = 200,
  SessionStatus status = SessionStatus.completed,
  SessionSource source = SessionSource.timer,
  String? note = 'hi',
  bool needsReview = false,
  int createdAt = 50,
  int updatedAt = 150,
  List<SegmentSnapshot>? segments,
}) {
  return SessionSnapshot(
    id: id,
    planId: planId,
    subjectId: subjectId,
    startedAt: startedAt,
    endedAt: endedAt,
    status: status,
    source: source,
    note: note,
    needsReview: needsReview,
    createdAt: createdAt,
    updatedAt: updatedAt,
    segments: segments ??
        const <SegmentSnapshot>[
          SegmentSnapshot(id: 'seg-1', startAt: 100, endAt: 200),
        ],
  );
}

void main() {
  group('EditedSegment', () {
    test('equal values are equal and hash alike (with id)', () {
      const a = EditedSegment(id: 'seg-1', startAt: 100, endAt: 200);
      const b = EditedSegment(id: 'seg-1', startAt: 100, endAt: 200);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('equal values are equal and hash alike (without id)', () {
      const a = EditedSegment(startAt: 100, endAt: 200);
      const b = EditedSegment(startAt: 100, endAt: 200);
      expect(a.id, isNull);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('a different id, start or end makes it unequal', () {
      const base = EditedSegment(id: 'seg-1', startAt: 100, endAt: 200);
      expect(base, isNot(const EditedSegment(id: 'seg-2', startAt: 100, endAt: 200)));
      expect(base, isNot(const EditedSegment(id: 'seg-1', startAt: 101, endAt: 200)));
      expect(base, isNot(const EditedSegment(id: 'seg-1', startAt: 100, endAt: 201)));
      expect(
        base,
        isNot(const EditedSegment(startAt: 100, endAt: 200)),
        reason: 'a stored id is not the same as a new segment',
      );
    });

    test('toString names the stored id, or new when absent', () {
      expect(
        const EditedSegment(id: 'seg-1', startAt: 100, endAt: 200).toString(),
        'EditedSegment(seg-1: 100 -> 200)',
      );
      expect(
        const EditedSegment(startAt: 100, endAt: 200).toString(),
        'EditedSegment(new: 100 -> 200)',
      );
    });
  });

  group('OccupiedRange', () {
    test('equality, hashCode and toString for a completed range', () {
      const a = OccupiedRange(sessionId: 'other', startedAt: 100, endedAt: 200);
      const b = OccupiedRange(sessionId: 'other', startedAt: 100, endedAt: 200);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), 'OccupiedRange(other: 100 -> 200)');
    });

    test('an active range has a null end and says active', () {
      const active = OccupiedRange(sessionId: 'other', startedAt: 100);
      expect(active.endedAt, isNull);
      expect(active.toString(), 'OccupiedRange(other: 100 -> active)');
      expect(
        active,
        isNot(const OccupiedRange(sessionId: 'other', startedAt: 100, endedAt: 200)),
      );
    });
  });

  group('SegmentSnapshot', () {
    test('equality, hashCode and toString', () {
      const a = SegmentSnapshot(id: 'seg-1', startAt: 100, endAt: 200);
      const b = SegmentSnapshot(id: 'seg-1', startAt: 100, endAt: 200);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), 'SegmentSnapshot(seg-1: 100 -> 200)');
      expect(a, isNot(const SegmentSnapshot(id: 'seg-2', startAt: 100, endAt: 200)));
    });
  });

  group('SessionSnapshot', () {
    test('equal snapshots are equal, hash alike and print a summary', () {
      final a = snapshot();
      final b = snapshot();
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), 'SessionSnapshot(session-1, completed, 100 -> 200, 1 segments)');
    });

    test('every stored field participates in equality', () {
      final base = snapshot();
      expect(base, isNot(snapshot(id: 'session-2')));
      expect(base, isNot(snapshot(planId: 'plan-2')));
      expect(base, isNot(snapshot(subjectId: null)));
      expect(base, isNot(snapshot(startedAt: 101)));
      expect(base, isNot(snapshot(endedAt: null)));
      expect(base, isNot(snapshot(status: SessionStatus.paused)));
      expect(base, isNot(snapshot(source: SessionSource.manual)));
      expect(base, isNot(snapshot(note: 'other')));
      expect(base, isNot(snapshot(needsReview: true)));
      expect(base, isNot(snapshot(createdAt: 51)));
      expect(base, isNot(snapshot(updatedAt: 151)));
      expect(
        base,
        isNot(
          snapshot(
            segments: const <SegmentSnapshot>[
              SegmentSnapshot(id: 'seg-1', startAt: 100, endAt: 201),
            ],
          ),
        ),
      );
    });

    test('segments are ordered as supplied and unmodifiable', () {
      final copy = snapshot(
        segments: const <SegmentSnapshot>[
          SegmentSnapshot(id: 'seg-1', startAt: 100, endAt: 150),
          SegmentSnapshot(id: 'seg-2', startAt: 160, endAt: 200),
        ],
      );
      expect(copy.segments.map((SegmentSnapshot s) => s.id).toList(), <String>['seg-1', 'seg-2']);
      expect(() => copy.segments.add(const SegmentSnapshot(id: 'x', startAt: 0, endAt: 1)), throwsUnsupportedError);
    });

    test('an active snapshot can carry a null end', () {
      final active = snapshot(endedAt: null, status: SessionStatus.running);
      expect(active.endedAt, isNull);
      expect(active.toString(), 'SessionSnapshot(session-1, running, 100 -> open, 1 segments)');
    });
  });

  group('EditValid', () {
    final List<EditedSegment> segments = <EditedSegment>[
      const EditedSegment(id: 'seg-1', startAt: 100, endAt: 150),
      const EditedSegment(id: 'seg-2', startAt: 160, endAt: 200),
    ];

    test('equality, hashCode and toString', () {
      final a = EditValid(segments: segments, startedAt: 100, endedAt: 200, durationMs: 90, note: 'hi');
      final b = EditValid(segments: segments, startedAt: 100, endedAt: 200, durationMs: 90, note: 'hi');
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), 'EditValid(100 -> 200, 90ms, 2 segments, note: hi)');
    });

    test('a different derived value makes it unequal', () {
      final base = EditValid(segments: segments, startedAt: 100, endedAt: 200, durationMs: 90, note: null);
      expect(
        base,
        isNot(EditValid(segments: segments, startedAt: 100, endedAt: 200, durationMs: 91, note: null)),
      );
      expect(
        base,
        isNot(EditValid(segments: segments, startedAt: 100, endedAt: 200, durationMs: 90, note: 'x')),
      );
      expect(
        base,
        isNot(
          EditValid(
            segments: const <EditedSegment>[
              EditedSegment(id: 'seg-1', startAt: 100, endAt: 150),
            ],
            startedAt: 100,
            endedAt: 200,
            durationMs: 90,
            note: null,
          ),
        ),
      );
    });

    test('segments are copied into an unmodifiable list', () {
      final mutable = <EditedSegment>[
        const EditedSegment(startAt: 100, endAt: 200),
      ];
      final valid = EditValid(segments: mutable, startedAt: 100, endedAt: 200, durationMs: 100, note: null);
      mutable.add(const EditedSegment(startAt: 300, endAt: 400));
      expect(valid.segments, hasLength(1));
      expect(() => valid.segments.clear(), throwsUnsupportedError);
    });
  });

  group('EditInvalid', () {
    test('equality, hashCode and toString without a conflict', () {
      const a = EditInvalid(ValidationCode.eNoTime);
      const b = EditInvalid(ValidationCode.eNoTime);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), 'EditInvalid(E_NO_TIME)');
      expect(a, isNot(const EditInvalid(ValidationCode.eFuture)));
    });

    test('a conflict participates in equality and printing', () {
      const conflict = OccupiedRange(sessionId: 'other', startedAt: 100, endedAt: 200);
      const a = EditInvalid(ValidationCode.eOverlap, conflict: conflict);
      const b = EditInvalid(ValidationCode.eOverlap, conflict: conflict);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(
        a,
        isNot(const EditInvalid(ValidationCode.eOverlap)),
      );
      expect(a.toString(), 'EditInvalid(E_OVERLAP, OccupiedRange(other: 100 -> 200))');
    });
  });

  group('SessionEditInput', () {
    test('equality, hashCode and unmodifiable segments', () {
      final a = SessionEditInput(
        sessionId: 'session-1',
        planId: 'plan-1',
        subjectId: 'subject-1',
        note: 'hi',
        segments: <EditedSegment>[const EditedSegment(startAt: 100, endAt: 200)],
      );
      final b = SessionEditInput(
        sessionId: 'session-1',
        planId: 'plan-1',
        subjectId: 'subject-1',
        note: 'hi',
        segments: <EditedSegment>[const EditedSegment(startAt: 100, endAt: 200)],
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), 'SessionEditInput(session-1, 1 segments, note: hi)');
      expect(
        a,
        isNot(
          SessionEditInput(
            sessionId: 'session-1',
            planId: 'plan-1',
            subjectId: 'subject-1',
            note: 'hi',
            segments: <EditedSegment>[const EditedSegment(startAt: 101, endAt: 200)],
          ),
        ),
      );
      expect(() => a.segments.clear(), throwsUnsupportedError);
    });
  });

  group('EditOutcome', () {
    test('equality, hashCode and toString', () {
      final previous = snapshot();
      final current = snapshot(updatedAt: 250, note: 'edited');
      final a = EditOutcome(previous: previous, current: current);
      final b = EditOutcome(previous: previous, current: current);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), 'EditOutcome(previous: session-1, current: session-1)');
      expect(a, isNot(EditOutcome(previous: previous)));
    });

    test('a delete outcome has no current and a restore has no previous', () {
      final deleted = EditOutcome(previous: snapshot());
      final restored = EditOutcome(current: snapshot());
      expect(deleted.current, isNull);
      expect(deleted.previous, isNotNull);
      expect(restored.previous, isNull);
      expect(restored.current, isNotNull);
      expect(deleted.toString(), 'EditOutcome(previous: session-1, current: null)');
    });
  });
}
