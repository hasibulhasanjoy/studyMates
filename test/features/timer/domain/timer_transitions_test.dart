import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/session_duration.dart';
import 'package:studymates/features/timer/domain/timer_exceptions.dart';
import 'package:studymates/features/timer/domain/timer_transitions.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

int utcMs(int hour, int minute) =>
    DateTime.utc(2026, 11, 10, hour, minute).millisecondsSinceEpoch;

Session runningSession({
  String id = 's1',
  String planId = 'p1',
  String? subjectId = 'sub1',
  required List<Segment> segments,
  int? startedAt,
}) {
  final start = startedAt ?? segments.first.startAt;
  return Session(
    id: id,
    planId: planId,
    subjectId: subjectId,
    startedAt: start,
    endedAt: null,
    status: SessionStatus.running,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: start,
    updatedAt: start,
    segments: segments,
  );
}

Session pausedSession({
  String id = 's1',
  String planId = 'p1',
  String? subjectId = 'sub1',
  required List<Segment> segments,
  int? startedAt,
}) {
  final start = startedAt ?? segments.first.startAt;
  return Session(
    id: id,
    planId: planId,
    subjectId: subjectId,
    startedAt: start,
    endedAt: null,
    status: SessionStatus.paused,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: start,
    updatedAt: start,
    segments: segments,
  );
}

Session completedSession({
  String id = 's1',
  String planId = 'p1',
  String? subjectId = 'sub1',
  required List<Segment> segments,
  int? startedAt,
  required int endedAt,
}) {
  final start = startedAt ?? segments.first.startAt;
  return Session(
    id: id,
    planId: planId,
    subjectId: subjectId,
    startedAt: start,
    endedAt: endedAt,
    status: SessionStatus.completed,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: start,
    updatedAt: start,
    segments: segments,
  );
}

void expectRepoCode(Object error, ValidationCode code) {
  expect(error, isA<RepositoryException>());
  expect((error as RepositoryException).code, code);
}

void main() {
  group('UI §6.1 dry run (pure transitions, fixed timestamps)', () {
    test('full lifecycle yields 100 minutes derived duration', () {
      final t0800 = utcMs(8, 0);
      final t0840 = utcMs(8, 40);
      final t0900 = utcMs(9, 0);
      final t0930 = utcMs(9, 30);
      final t0945 = utcMs(9, 45);
      final t1015 = utcMs(10, 15);

      var s = applyStart(
        id: 'session-1',
        planId: 'plan-1',
        subjectId: 'subject-1',
        segmentId: 'seg-1',
        now: t0800,
      );
      expect(s.status, SessionStatus.running);
      expect(s.startedAt, t0800);
      expect(s.endedAt, isNull);
      expect(s.segments, hasLength(1));
      expect(s.segments.single.startAt, t0800);
      expect(s.segments.single.endAt, isNull);

      s = applyPause(s, t0840);
      expect(s.status, SessionStatus.paused);
      expect(s.segments, hasLength(1));
      expect(s.segments.single.startAt, t0800);
      expect(s.segments.single.endAt, t0840);
      expect(s.endedAt, isNull);

      s = applyResume(s, t0900, newSegmentId: 'seg-2');
      expect(s.status, SessionStatus.running);
      expect(s.segments, hasLength(2));
      expect(s.segments[0].id, 'seg-1');
      expect(s.segments[0].startAt, t0800);
      expect(s.segments[0].endAt, t0840);
      expect(s.segments[1].startAt, t0900);
      expect(s.segments[1].endAt, isNull);

      s = applyPause(s, t0930);
      expect(s.status, SessionStatus.paused);
      expect(s.segments[1].endAt, t0930);

      s = applyResume(s, t0945, newSegmentId: 'seg-3');
      expect(s.status, SessionStatus.running);
      expect(s.segments, hasLength(3));
      expect(s.segments[2].startAt, t0945);
      expect(s.segments[2].endAt, isNull);

      s = applyStop(s, stopAt: t1015, now: t1015);
      expect(s.status, SessionStatus.completed);
      expect(s.endedAt, t1015);
      expect(s.segments, hasLength(3));
      expect(s.segments[0].startAt, t0800);
      expect(s.segments[0].endAt, t0840);
      expect(s.segments[1].startAt, t0900);
      expect(s.segments[1].endAt, t0930);
      expect(s.segments[2].startAt, t0945);
      expect(s.segments[2].endAt, t1015);

      expect(
        sessionDuration(s.segments, t1015),
        const Duration(minutes: 100),
      );
    });
  });

  test('stop while paused uses pause time and ignores stopAt', () {
    final t0800 = utcMs(8, 0);
    final t0840 = utcMs(8, 40);
    final t0930 = utcMs(9, 30);

    var s = applyStart(
      id: 's1',
      planId: 'p1',
      segmentId: 'seg-1',
      now: t0800,
    );
    s = applyPause(s, t0840);
    s = applyStop(s, stopAt: t0930, now: t0930);

    expect(s.status, SessionStatus.completed);
    expect(s.endedAt, t0840);
    expect(s.segments.last.endAt, t0840);
    expect(sessionDuration(s.segments, t0930), const Duration(minutes: 40));
  });

  group('invalid (state, action) pairs throw InvalidTransitionException', () {
    final t0800 = utcMs(8, 0);
    final t0830 = utcMs(8, 30);
    final t0840 = utcMs(8, 40);
    final t0900 = utcMs(9, 0);

    final running = runningSession(
      segments: [Segment(id: 'seg-1', startAt: t0800, endAt: null)],
    );
    final paused = pausedSession(
      segments: [Segment(id: 'seg-1', startAt: t0800, endAt: t0840)],
    );
    final completed = completedSession(
      segments: [Segment(id: 'seg-1', startAt: t0800, endAt: t0840)],
      endedAt: t0840,
    );

    final cases = <({Session? state, String action, void Function() run})>[
      (
        state: null,
        action: 'pause',
        run: () => applyPause(null, t0830),
      ),
      (
        state: null,
        action: 'resume',
        run: () => applyResume(null, t0830, newSegmentId: 'x'),
      ),
      (
        state: null,
        action: 'stop',
        run: () => applyStop(null, stopAt: t0830, now: t0830),
      ),
      (
        state: null,
        action: 'discard',
        run: () => requireDiscardable(null),
      ),
      (
        state: paused,
        action: 'pause',
        run: () => applyPause(paused, t0900),
      ),
      (
        state: running,
        action: 'resume',
        run: () => applyResume(running, t0830, newSegmentId: 'x'),
      ),
      (
        state: completed,
        action: 'pause',
        run: () => applyPause(completed, t0900),
      ),
      (
        state: completed,
        action: 'resume',
        run: () => applyResume(completed, t0900, newSegmentId: 'x'),
      ),
      (
        state: completed,
        action: 'stop',
        run: () => applyStop(completed, stopAt: t0900, now: t0900),
      ),
      (
        state: completed,
        action: 'discard',
        run: () => requireDiscardable(completed),
      ),
    ];

    for (final c in cases) {
      final from = c.state == null
          ? 'none'
          : switch (c.state!.status) {
              SessionStatus.running => 'RUNNING',
              SessionStatus.paused => 'PAUSED',
              SessionStatus.completed => 'COMPLETED',
            };
      test('$from + ${c.action} throws InvalidTransitionException', () {
        expect(
          c.run,
          throwsA(
            isA<InvalidTransitionException>()
                .having((e) => e.from, 'from', from)
                .having((e) => e.action, 'action', c.action),
          ),
        );
      });
    }
  });

  test('applyStart with an active session throws E_ACTIVE_EXISTS', () {
    final t0800 = utcMs(8, 0);
    final active = runningSession(
      segments: [Segment(id: 'seg-1', startAt: t0800, endAt: null)],
    );
    expect(
      () => applyStart(
        id: 's2',
        planId: 'p1',
        segmentId: 'seg-2',
        now: utcMs(8, 30),
        active: active,
      ),
      throwsA(
        isA<RepositoryException>().having(
          (e) => e.code,
          'code',
          ValidationCode.eActiveExists,
        ),
      ),
    );
  });

  group('RUNNING stop validation', () {
    test('stopAt before open segment start throws E_END_BEFORE_START', () {
      final t0800 = utcMs(8, 0);
      final t0750 = utcMs(7, 50);
      final running = runningSession(
        segments: [Segment(id: 'seg-1', startAt: t0800, endAt: null)],
      );
      expect(
        () => applyStop(running, stopAt: t0750, now: utcMs(8, 10)),
        throwsA(
          isA<RepositoryException>().having(
            (e) => e.code,
            'code',
            ValidationCode.eEndBeforeStart,
          ),
        ),
      );
    });

    test('stopAt in the future throws E_FUTURE', () {
      final t0800 = utcMs(8, 0);
      final running = runningSession(
        segments: [Segment(id: 'seg-1', startAt: t0800, endAt: null)],
      );
      expect(
        () => applyStop(running, stopAt: utcMs(8, 20), now: utcMs(8, 10)),
        throwsA(
          isA<RepositoryException>().having(
            (e) => e.code,
            'code',
            ValidationCode.eFuture,
          ),
        ),
      );
    });
  });

  test('pause with now equal to open segment start throws E_END_BEFORE_START',
      () {
    final t0800 = utcMs(8, 0);
    final running = runningSession(
      segments: [Segment(id: 'seg-1', startAt: t0800, endAt: null)],
    );
    expect(
      () => applyPause(running, t0800),
      throwsA(
        isA<RepositoryException>().having(
          (e) => e.code,
          'code',
          ValidationCode.eEndBeforeStart,
        ),
      ),
    );
  });

  group('note length validation', () {
    test('281 chars throws ArgumentError', () {
      final t0800 = utcMs(8, 0);
      final running = runningSession(
        segments: [Segment(id: 'seg-1', startAt: t0800, endAt: null)],
      );
      final longNote = 'a' * 281;
      expect(
        () => applyStop(running, stopAt: t0800 + 1000, now: t0800 + 1000,
            note: longNote),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('280 chars passes', () {
      final t0800 = utcMs(8, 0);
      final running = runningSession(
        segments: [Segment(id: 'seg-1', startAt: t0800, endAt: null)],
      );
      final note = 'b' * 280;
      final stopped = applyStop(
        running,
        stopAt: utcMs(8, 30),
        now: utcMs(8, 30),
        note: note,
      );
      expect(stopped.note, note);
      expect(stopped.note!.length, 280);
    });
  });

  test('input objects are not mutated', () {
    final t0800 = utcMs(8, 0);
    final t0840 = utcMs(8, 40);
    final originalSegments = [
      Segment(id: 'seg-1', startAt: t0800, endAt: null),
    ];
    final original = runningSession(
      segments: List<Segment>.from(originalSegments),
      startedAt: t0800,
    );
    final beforeSegments = List<Segment>.from(original.segments);
    final beforeStatus = original.status;
    final beforeEnded = original.endedAt;

    final paused = applyPause(original, t0840);

    expect(original.status, beforeStatus);
    expect(original.endedAt, beforeEnded);
    expect(original.segments.length, beforeSegments.length);
    expect(original.segments.first.endAt, isNull);
    expect(paused.status, SessionStatus.paused);
    expect(paused.segments.last.endAt, t0840);
  });
}
