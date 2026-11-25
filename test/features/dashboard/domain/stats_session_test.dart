import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

int minutes(int value) => Duration(minutes: value).inMilliseconds;

const int base = 1_800_000_000_000;

Segment seg(String id, int startMin, int? endMin) => Segment(
  id: id,
  startAt: base + minutes(startMin),
  endAt: endMin == null ? null : base + minutes(endMin),
);

StatsSession sessionWith(
  List<Segment> segments, {
  String? subjectId = 'subject-1',
  String? subjectName = 'English',
  int? subjectColor = 0xFF00AA55,
  SessionSource source = SessionSource.timer,
  String? note,
  bool needsReview = false,
}) {
  return StatsSession(
    id: 'session-1',
    planId: 'plan-1',
    planName: 'BCS',
    planColor: 0xFF5B5BD6,
    subjectId: subjectId,
    subjectName: subjectName,
    subjectColor: subjectColor,
    startedAtMs: segments.isEmpty ? base : segments.first.startAt,
    endedAtMs: segments.isEmpty
        ? base
        : (segments.last.endAt ?? segments.last.startAt),
    note: note,
    source: source,
    needsReview: needsReview,
    segments: segments,
  );
}

void main() {
  group('StatsSession.durationMs', () {
    test('one closed segment', () {
      expect(sessionWith([seg('a', 0, 40)]).durationMs, minutes(40));
    });

    test('two segments with a pause excluded', () {
      final StatsSession s = sessionWith([
        seg('a', 0, 40),
        seg('b', 60, 90),
      ]);
      // Pause 40 -> 60 is not studied time.
      expect(s.durationMs, minutes(70));
    });

    test('three segments from the UI 6.1 example: 40 + 30 + 30 = 100 min', () {
      final StatsSession s = sessionWith([
        seg('a', 0, 40),
        seg('b', 60, 90),
        seg('c', 105, 135),
      ]);
      expect(s.durationMs, minutes(100));
    });

    test('an open segment contributes 0 and never uses now', () {
      final StatsSession s = sessionWith([
        seg('a', 0, 40),
        seg('b', 50, null),
      ]);
      expect(s.durationMs, minutes(40));
    });

    test('only an open segment gives 0', () {
      expect(sessionWith([seg('a', 0, null)]).durationMs, 0);
    });

    test('no segments gives 0', () {
      expect(sessionWith(const <Segment>[]).durationMs, 0);
    });

    test('a degenerate segment (end at or before start) contributes 0', () {
      expect(
        sessionWith([seg('a', 10, 10), seg('b', 20, 15)]).durationMs,
        0,
      );
    });
  });

  group('StatsSession', () {
    test('keeps plan and subject data, including a null subject', () {
      final StatsSession s = sessionWith(
        [seg('a', 0, 30)],
        subjectId: null,
        subjectName: null,
        subjectColor: null,
        note: 'read chapter 3',
        source: SessionSource.manual,
        needsReview: true,
      );

      expect(s.planId, 'plan-1');
      expect(s.planName, 'BCS');
      expect(s.planColor, 0xFF5B5BD6);
      expect(s.subjectId, isNull);
      expect(s.subjectName, isNull);
      expect(s.subjectColor, isNull);
      expect(s.note, 'read chapter 3');
      expect(s.source, SessionSource.manual);
      expect(s.needsReview, isTrue);
      expect(s.startedAtMs, base);
      expect(s.endedAtMs, base + minutes(30));
    });

    test('segments are unmodifiable', () {
      final StatsSession s = sessionWith([seg('a', 0, 30)]);
      expect(() => s.segments.add(seg('b', 40, 50)), throwsUnsupportedError);
    });

    test('equality compares every field and the segment list', () {
      final StatsSession a = sessionWith([seg('a', 0, 40), seg('b', 50, 60)]);
      final StatsSession b = sessionWith([seg('a', 0, 40), seg('b', 50, 60)]);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(sessionWith([seg('a', 0, 40)])));
      expect(a, isNot(sessionWith([seg('a', 0, 40), seg('b', 50, 61)])));
    });
  });
}
