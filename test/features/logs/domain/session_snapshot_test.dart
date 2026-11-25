import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/timer/domain/session.dart';

/// Snapshot of a completed session: 100 -> 400 with two segments.
SessionSnapshot snapshot({
  String id = 'session-1',
  String planId = 'plan-1',
  String? subjectId = 'sub-1',
  int startedAt = 100,
  int? endedAt = 400,
  SessionStatus status = SessionStatus.completed,
  SessionSource source = SessionSource.timer,
  String? note = 'note',
  bool needsReview = true,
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
          SegmentSnapshot(id: 'seg-2', startAt: 250, endAt: 400),
        ],
  );
}

void main() {
  group('SessionSnapshot (T-23)', () {
    test('carries every column of the session row and its segments', () {
      final SessionSnapshot value = snapshot();
      expect(value.id, 'session-1');
      expect(value.planId, 'plan-1');
      expect(value.subjectId, 'sub-1');
      expect(value.startedAt, 100);
      expect(value.endedAt, 400);
      expect(value.status, SessionStatus.completed);
      expect(value.source, SessionSource.timer);
      expect(value.note, 'note');
      expect(value.needsReview, isTrue);
      expect(value.createdAt, 50);
      expect(value.updatedAt, 150);
      expect(
        value.segments.map((SegmentSnapshot s) => s.id).toList(),
        <String>['seg-1', 'seg-2'],
      );
      expect(value.segments.first.startAt, 100);
      expect(value.segments.first.endAt, 200);
      expect(value.segments.last.startAt, 250);
      expect(value.segments.last.endAt, 400);
    });

    test('keeps the segment order it was given', () {
      final SessionSnapshot value = snapshot(
        segments: const <SegmentSnapshot>[
          SegmentSnapshot(id: 'second', startAt: 250, endAt: 400),
          SegmentSnapshot(id: 'first', startAt: 100, endAt: 200),
        ],
      );
      expect(
        value.segments.map((SegmentSnapshot s) => s.id).toList(),
        <String>['second', 'first'],
      );
    });

    test('the segment list is an unmodifiable copy', () {
      final List<SegmentSnapshot> source = <SegmentSnapshot>[
        const SegmentSnapshot(id: 'seg-1', startAt: 100, endAt: 200),
      ];
      final SessionSnapshot value = snapshot(segments: source);
      source.add(const SegmentSnapshot(id: 'seg-2', startAt: 250, endAt: 400));
      expect(value.segments, hasLength(1));
      expect(
        () => value.segments.add(
          const SegmentSnapshot(id: 'x', startAt: 0, endAt: 1),
        ),
        throwsUnsupportedError,
      );
    });

    test('equality and hashCode cover every field and every segment', () {
      expect(snapshot(), equals(snapshot()));
      expect(snapshot().hashCode, equals(snapshot().hashCode));
      expect(snapshot(), isNot(snapshot(id: 'session-2')));
      expect(snapshot(), isNot(snapshot(planId: 'plan-2')));
      expect(snapshot(), isNot(snapshot(subjectId: null)));
      expect(snapshot(), isNot(snapshot(startedAt: 101)));
      expect(snapshot(), isNot(snapshot(endedAt: 401)));
      expect(snapshot(), isNot(snapshot(status: SessionStatus.paused)));
      expect(snapshot(), isNot(snapshot(source: SessionSource.manual)));
      expect(snapshot(), isNot(snapshot(note: 'other')));
      expect(snapshot(), isNot(snapshot(needsReview: false)));
      expect(snapshot(), isNot(snapshot(createdAt: 51)));
      expect(snapshot(), isNot(snapshot(updatedAt: 151)));
      expect(
        snapshot(),
        isNot(
          snapshot(
            segments: const <SegmentSnapshot>[
              SegmentSnapshot(id: 'seg-1', startAt: 100, endAt: 200),
            ],
          ),
        ),
      );
    });

    test('an active snapshot carries an open last segment', () {
      final SessionSnapshot running = snapshot(
        endedAt: null,
        status: SessionStatus.running,
        segments: const <SegmentSnapshot>[
          SegmentSnapshot(id: 'seg-1', startAt: 100, endAt: null),
        ],
      );
      expect(running.endedAt, isNull);
      expect(running.segments.single.endAt, isNull);
      expect(
        running.segments.single.toString(),
        'SegmentSnapshot(seg-1: 100 -> open)',
      );
      expect(
        running.toString(),
        'SessionSnapshot(session-1, running, 100 -> open, 1 segments)',
      );
    });
  });
}
