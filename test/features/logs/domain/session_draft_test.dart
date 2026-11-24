import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/logs/domain/session_draft.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

/// 10 Nov 2026 in the test machine's local zone.
int at(int hour, int minute, {int second = 0}) =>
    DateTime(2026, 11, 10, hour, minute, second).millisecondsSinceEpoch;

Session _session({
  String id = 's1',
  String planId = 'p1',
  String? subjectId = 'sub1',
  String? note,
  SessionStatus status = SessionStatus.completed,
  required List<Segment> segments,
}) {
  return Session(
    id: id,
    planId: planId,
    subjectId: subjectId,
    startedAt: segments.first.startAt,
    endedAt: status == SessionStatus.completed ? segments.last.endAt : null,
    status: status,
    source: SessionSource.timer,
    note: note,
    needsReview: false,
    createdAt: at(7, 0),
    updatedAt: at(11, 0),
    segments: segments,
  );
}

SessionDraft _dryRunStart() {
  return SessionDraft(
    sessionId: 's1',
    planId: 'p1',
    subjectId: 'sub1',
    segments: <DraftSegment>[
      DraftSegment(key: 'a', startMs: at(8, 0), endMs: at(8, 40)),
      DraftSegment(key: 'b', startMs: at(9, 10), endMs: at(10, 0)),
    ],
  );
}

void main() {
  group('fromSession', () {
    test('copies plan, subject, note and segments with stored ids', () {
      final Session session = _session(
        note: 'Read chapter 3',
        segments: <Segment>[
          Segment(id: 'seg-a', startAt: at(8, 0), endAt: at(8, 40)),
          Segment(id: 'seg-b', startAt: at(9, 10), endAt: at(10, 0)),
        ],
      );

      final SessionDraft draft = SessionDraft.fromSession(
        session,
        nowMs: at(12, 0),
      );

      expect(draft.sessionId, 's1');
      expect(draft.planId, 'p1');
      expect(draft.subjectId, 'sub1');
      expect(draft.note, 'Read chapter 3');
      expect(draft.segments.map((DraftSegment s) => s.key), <String>[
        'seg-a',
        'seg-b',
      ]);
      expect(draft.segments.first.startMs, at(8, 0));
      expect(draft.segments.last.endMs, at(10, 0));
    });

    test('an open segment uses now as its end', () {
      final Session session = _session(
        status: SessionStatus.running,
        segments: <Segment>[
          Segment(id: 'seg-a', startAt: at(8, 0), endAt: at(8, 40)),
          Segment(id: 'seg-b', startAt: at(9, 10), endAt: null),
        ],
      );

      final SessionDraft draft = SessionDraft.fromSession(
        session,
        nowMs: at(11, 0),
      );

      expect(draft.segments.last.endMs, at(11, 0));
    });

    test('sorts the stored segments by start time', () {
      final Session session = _session(
        segments: <Segment>[
          Segment(id: 'late', startAt: at(9, 10), endAt: at(10, 0)),
          Segment(id: 'early', startAt: at(8, 0), endAt: at(8, 40)),
        ],
      );

      final SessionDraft draft = SessionDraft.fromSession(
        session,
        nowMs: at(12, 0),
      );

      expect(draft.segments.first.key, 'early');
      expect(draft.firstStartMs, at(8, 0));
      expect(draft.lastEndMs, at(10, 0));
    });
  });

  group('duration', () {
    test('dry run A: 8:00-8:40 and 9:10-10:00 total 90 minutes', () {
      expect(_dryRunStart().totalDurationMs,
          const Duration(minutes: 90).inMilliseconds);
    });

    test('dry run A after extending the last end to 10:30 totals 120m', () {
      final SessionDraft draft = _dryRunStart()
          .updateSegment('b', at(9, 10), at(10, 30));
      expect(draft.totalDurationMs,
          const Duration(minutes: 120).inMilliseconds);
      expect(draft.segments.last.endMs, at(10, 30));
      expect(draft.segments.length, 2);
    });

    test('dry run B: one segment 8:00-8:20 totals 20 minutes', () {
      final SessionDraft draft = _dryRunStart()
          .removeSegment('b')
          .updateSegment('a', at(8, 0), at(8, 20));
      expect(draft.segments.length, 1);
      expect(draft.totalDurationMs,
          const Duration(minutes: 20).inMilliseconds);
    });

    test('open-ended edits never count negative time', () {
      final SessionDraft draft = _dryRunStart()
          .updateSegment('a', at(8, 40), at(8, 0));
      expect(draft.totalDurationMs,
          const Duration(minutes: 50).inMilliseconds);
    });
  });

  group('segment operations', () {
    test('updateSegment replaces one segment and keeps the others', () {
      final SessionDraft draft = _dryRunStart()
          .updateSegment('a', at(8, 5), at(8, 50));
      expect(draft.segments.first.startMs, at(8, 5));
      expect(draft.segments.first.endMs, at(8, 50));
      expect(draft.segments.last, _dryRunStart().segments.last);
    });

    test('updateSegment keeps seconds of untouched times', () {
      final SessionDraft draft = SessionDraft(
        sessionId: 's1',
        planId: 'p1',
        segments: <DraftSegment>[
          DraftSegment(key: 'a', startMs: at(8, 0, second: 37), endMs: at(8, 40)),
        ],
      ).updateSegment('a', at(8, 0, second: 37), at(8, 45));
      expect(draft.segments.first.startMs % 60000, 37000);
      expect(draft.segments.first.endMs, at(8, 45));
    });

    test('updateSegment with an unknown key is a no-op', () {
      final SessionDraft draft = _dryRunStart();
      expect(draft.updateSegment('missing', at(1, 0), at(2, 0)), draft);
    });

    test('addSegment inserts in start order', () {
      final SessionDraft draft = _dryRunStart()
          .addSegment(at(8, 45), at(9, 0), key: 'middle');
      expect(draft.segments.map((DraftSegment s) => s.key),
          <String>['a', 'middle', 'b']);
      expect(draft.totalDurationMs,
          const Duration(minutes: 105).inMilliseconds);
    });

    test('addSegment generates a key when none is given', () {
      final SessionDraft draft = _dryRunStart()
          .addSegment(at(8, 45), at(9, 0));
      expect(draft.segments.length, 3);
      expect(
        draft.segments.map((DraftSegment s) => s.key).toSet().length,
        3,
      );
    });

    test('removeSegment removes the segment', () {
      final SessionDraft draft = _dryRunStart().removeSegment('a');
      expect(draft.segments.length, 1);
      expect(draft.segments.single.key, 'b');
    });

    test('removeSegment keeps the last remaining segment', () {
      final SessionDraft one = _dryRunStart().removeSegment('b');
      expect(one.removeSegment('a'), same(one));
      expect(one.canRemoveSegment, isFalse);
    });

    test('mergeWithNext joins the two segments and removes the pause', () {
      final SessionDraft draft = _dryRunStart().mergeWithNext('a');
      expect(draft.segments.length, 1);
      expect(draft.segments.single.key, 'a');
      expect(draft.segments.single.startMs, at(8, 0));
      expect(draft.segments.single.endMs, at(10, 0));
      expect(draft.totalDurationMs,
          const Duration(minutes: 120).inMilliseconds);
    });

    test('mergeWithNext on the last segment is a no-op', () {
      final SessionDraft draft = _dryRunStart();
      expect(draft.mergeWithNext('b'), same(draft));
    });

    test('gapAfter returns the pause length and zero for the last row', () {
      final SessionDraft draft = _dryRunStart();
      expect(draft.gapAfter(0),
          const Duration(minutes: 30).inMilliseconds);
      expect(draft.gapAfter(1), 0);
      expect(draft.gapAfter(9), 0);
    });

    test('segments are unmodifiable', () {
      expect(
        () => _dryRunStart().segments.add(
          DraftSegment(key: 'x', startMs: at(1, 0), endMs: at(2, 0)),
        ),
        throwsUnsupportedError,
      );
    });
  });

  group('isDirtyAgainst', () {
    test('an unchanged draft is not dirty', () {
      expect(_dryRunStart().isDirtyAgainst(_dryRunStart()), isFalse);
    });

    test('a changed segment time is dirty', () {
      final SessionDraft changed = _dryRunStart()
          .updateSegment('b', at(9, 10), at(10, 30));
      expect(changed.isDirtyAgainst(_dryRunStart()), isTrue);
    });

    test('reverting a change makes it clean again', () {
      final SessionDraft reverted = _dryRunStart()
          .updateSegment('b', at(9, 10), at(10, 30))
          .updateSegment('b', at(9, 10), at(10, 0));
      expect(reverted.isDirtyAgainst(_dryRunStart()), isFalse);
    });

    test('the note is compared trimmed', () {
      final SessionDraft original = _dryRunStart().copyWith(note: '  hi  ');
      final SessionDraft draft = _dryRunStart().copyWith(note: 'hi');
      expect(draft.isDirtyAgainst(original), isFalse);
      expect(
        _dryRunStart().copyWith(note: 'hi there').isDirtyAgainst(original),
        isTrue,
      );
    });

    test('plan and subject changes are dirty', () {
      expect(
        _dryRunStart().copyWith(planId: 'p2').isDirtyAgainst(_dryRunStart()),
        isTrue,
      );
      expect(
        _dryRunStart().copyWith(subjectId: null).isDirtyAgainst(_dryRunStart()),
        isTrue,
      );
    });

    test('segment keys are ignored', () {
      final SessionDraft renamed = SessionDraft(
        sessionId: 's1',
        planId: 'p1',
        subjectId: 'sub1',
        segments: <DraftSegment>[
          DraftSegment(key: 'x', startMs: at(8, 0), endMs: at(8, 40)),
          DraftSegment(key: 'y', startMs: at(9, 10), endMs: at(10, 0)),
        ],
      );
      expect(renamed.isDirtyAgainst(_dryRunStart()), isFalse);
    });

    test('adding a segment is dirty', () {
      expect(
        _dryRunStart()
            .addSegment(at(11, 0), at(11, 15), key: 'c')
            .isDirtyAgainst(_dryRunStart()),
        isTrue,
      );
    });
  });

  group('toInput', () {
    test('passes the draft to the repository input', () {
      final SessionDraft draft = _dryRunStart().copyWith(
        note: '  notes  ',
        subjectId: null,
      );
      final input = draft.toInput();

      expect(input.sessionId, 's1');
      expect(input.planId, 'p1');
      expect(input.subjectId, isNull);
      expect(input.note, '  notes  ');
      expect(input.segments.length, 2);
      expect(input.segments.first.id, 'a');
      expect(input.segments.first.startAt, at(8, 0));
      expect(input.segments.last.endAt, at(10, 0));
    });
  });

  test('value equality ignores list identity', () {
    expect(_dryRunStart(), _dryRunStart());
    expect(_dryRunStart().hashCode, _dryRunStart().hashCode);
    expect(_dryRunStart() == _dryRunStart().copyWith(planId: 'p2'), isFalse);
  });
}
