import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/features/timer/data/session_mappers.dart';
import 'package:studymates/features/timer/domain/session.dart' as domain;

SessionRow sessionRow({
  required String id,
  required dbconv.SessionStatus status,
  required int startedAt,
  required int? endedAt,
  String planId = 'plan-1',
  String? subjectId = 'sub-1',
  dbconv.SessionSource source = dbconv.SessionSource.timer,
  String? note,
  bool needsReview = false,
  int? createdAt,
  int? updatedAt,
}) {
  return SessionRow(
    id: id,
    planId: planId,
    subjectId: subjectId,
    startedAt: startedAt,
    endedAt: endedAt,
    status: status,
    source: source,
    note: note,
    needsReview: needsReview,
    createdAt: createdAt ?? startedAt,
    updatedAt: updatedAt ?? startedAt,
  );
}

SegmentRow segmentRow({
  required String id,
  required String sessionId,
  required int startAt,
  required int? endAt,
  int createdAt = 0,
  int updatedAt = 0,
}) {
  return SegmentRow(
    id: id,
    sessionId: sessionId,
    startAt: startAt,
    endAt: endAt,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

void main() {
  const t0800 = 1000;
  const t0840 = 3400;
  const t0900 = 4000;
  const t0930 = 5800;

  group('sessionFromRows round trip', () {
    test('RUNNING session', () {
      final row = sessionRow(
        id: 's1',
        status: dbconv.SessionStatus.running,
        startedAt: t0800,
        endedAt: null,
      );
      final segs = [
        segmentRow(id: 'g1', sessionId: 's1', startAt: t0800, endAt: null),
      ];

      final session = sessionFromRows(row, segs);
      expect(session.status, domain.SessionStatus.running);
      expect(session.source, domain.SessionSource.timer);
      expect(session.endedAt, isNull);
      expect(session.segments, hasLength(1));
      expect(session.segments.single.endAt, isNull);

      final comp = sessionToCompanion(session);
      expect(comp.id.value, 's1');
      expect(comp.status.value, dbconv.SessionStatus.running);
      expect(comp.endedAt.value, isNull);

      final segComp = segmentToCompanion(
        session.segments.single,
        's1',
        nowMs: 999,
      );
      expect(segComp.sessionId.value, 's1');
      expect(segComp.startAt.value, t0800);
      expect(segComp.endAt.value, isNull);
      expect(segComp.createdAt.value, 999);
      expect(segComp.updatedAt.value, 999);
    });

    test('PAUSED session', () {
      final row = sessionRow(
        id: 's2',
        status: dbconv.SessionStatus.paused,
        startedAt: t0800,
        endedAt: null,
      );
      final segs = [
        segmentRow(id: 'g1', sessionId: 's2', startAt: t0800, endAt: t0840),
      ];
      final session = sessionFromRows(row, segs);
      expect(session.status, domain.SessionStatus.paused);
      expect(session.endedAt, isNull);
      expect(session.segments.single.endAt, t0840);
      expect(
        sessionToCompanion(session).status.value,
        dbconv.SessionStatus.paused,
      );
    });

    test('COMPLETED session', () {
      final row = sessionRow(
        id: 's3',
        status: dbconv.SessionStatus.completed,
        startedAt: t0800,
        endedAt: t0930,
      );
      final segs = [
        segmentRow(id: 'g1', sessionId: 's3', startAt: t0800, endAt: t0840),
        segmentRow(id: 'g2', sessionId: 's3', startAt: t0900, endAt: t0930),
      ];
      final session = sessionFromRows(row, segs);
      expect(session.status, domain.SessionStatus.completed);
      expect(session.endedAt, t0930);
      expect(session.segments, hasLength(2));
      expect(
        sessionToCompanion(session).status.value,
        dbconv.SessionStatus.completed,
      );
      expect(sessionToCompanion(session).endedAt.value, t0930);
    });
  });

  test('segments come out sorted even if rows come in shuffled', () {
    final row = sessionRow(
      id: 's1',
      status: dbconv.SessionStatus.completed,
      startedAt: t0800,
      endedAt: t0930,
    );
    final segs = [
      segmentRow(id: 'g2', sessionId: 's1', startAt: t0900, endAt: t0930),
      segmentRow(id: 'g1', sessionId: 's1', startAt: t0800, endAt: t0840),
    ];
    final session = sessionFromRows(row, segs);
    expect(session.segments.map((s) => s.id).toList(), ['g1', 'g2']);
    expect(session.segments.first.startAt, t0800);
  });

  test('mismatched status/segments row throws StateError', () {
    final row = sessionRow(
      id: 's1',
      status: dbconv.SessionStatus.running,
      startedAt: t0800,
      endedAt: null,
    );
    // RUNNING but no open segment
    final segs = [
      segmentRow(id: 'g1', sessionId: 's1', startAt: t0800, endAt: t0840),
    ];
    expect(() => sessionFromRows(row, segs), throwsA(isA<StateError>()));
  });

  test('groupJoinRows groups two sessions with correct segment counts', () {
    final s1 = sessionRow(
      id: 's1',
      status: dbconv.SessionStatus.completed,
      startedAt: t0800,
      endedAt: t0900,
    );
    final s2 = sessionRow(
      id: 's2',
      status: dbconv.SessionStatus.completed,
      startedAt: t0900,
      endedAt: t0930,
    );
    final rows = <({SessionRow session, SegmentRow? segment})>[
      (
        session: s2,
        segment: segmentRow(
          id: 'g3',
          sessionId: 's2',
          startAt: t0900,
          endAt: t0930,
        ),
      ),
      (
        session: s1,
        segment: segmentRow(
          id: 'g2',
          sessionId: 's1',
          startAt: t0840,
          endAt: t0900,
        ),
      ),
      (
        session: s1,
        segment: segmentRow(
          id: 'g1',
          sessionId: 's1',
          startAt: t0800,
          endAt: t0840,
        ),
      ),
    ];

    final sessions = groupJoinRows(rows);
    expect(sessions, hasLength(2));
    // ordered by started_at ascending
    expect(sessions[0].id, 's1');
    expect(sessions[1].id, 's2');
    expect(sessions[0].segments, hasLength(2));
    expect(sessions[0].segments.map((s) => s.id), ['g1', 'g2']);
    expect(sessions[1].segments, hasLength(1));
    expect(sessions[1].segments.single.id, 'g3');
  });
}
