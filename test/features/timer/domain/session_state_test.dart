import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/session_state.dart';

int at(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 11, 11, hour, minute, second).millisecondsSinceEpoch;

Segment seg(String id, int start, int? end) =>
    Segment(id: id, startAt: start, endAt: end);

void main() {
  group('deriveSessionState (I3, I4)', () {
    test('running: one open segment, it is the last one', () {
      final SessionStatus state = deriveSessionState(
        <Segment>[seg('s1', at(8, 0), at(8, 40)), seg('s2', at(9, 0), null)],
        null,
      );
      expect(state, SessionStatus.running);
    });

    test('running from a single open segment', () {
      expect(
        deriveSessionState(<Segment>[seg('s1', at(8, 0), null)], null),
        SessionStatus.running,
      );
    });

    test('paused: no open segment, ended_at null', () {
      final SessionStatus state = deriveSessionState(
        <Segment>[seg('s1', at(8, 0), at(8, 40)), seg('s2', at(9, 0), at(9, 30))],
        null,
      );
      expect(state, SessionStatus.paused);
    });

    test('completed: no open segment, ended_at == last.end_at', () {
      final SessionStatus state = deriveSessionState(
        <Segment>[seg('s1', at(8, 0), at(8, 40)), seg('s2', at(9, 0), at(9, 30))],
        at(9, 30),
      );
      expect(state, SessionStatus.completed);
    });

    test('single completed segment', () {
      expect(
        deriveSessionState(<Segment>[seg('s1', at(8, 0), at(9, 0))], at(9, 0)),
        SessionStatus.completed,
      );
    });

    test('empty list throws', () {
      expect(
        () => deriveSessionState(<Segment>[], null),
        throwsA(isA<InvariantViolation>()),
      );
    });

    test('open segment that is not last throws', () {
      expect(
        () => deriveSessionState(
          <Segment>[seg('s1', at(8, 0), null), seg('s2', at(9, 0), at(9, 30))],
          null,
        ),
        throwsA(
          isA<InvariantViolation>().having(
            (InvariantViolation e) => e.message,
            'message',
            contains('open segment must be the last'),
          ),
        ),
      );
    });

    test('ended_at set with an open segment throws', () {
      expect(
        () => deriveSessionState(
          <Segment>[seg('s1', at(8, 0), null)],
          at(9, 0),
        ),
        throwsA(isA<InvariantViolation>()),
      );
    });

    test('ended_at != last.end_at throws (I4)', () {
      expect(
        () => deriveSessionState(
          <Segment>[seg('s1', at(8, 0), at(9, 0))],
          at(9, 5),
        ),
        throwsA(
          isA<InvariantViolation>().having(
            (InvariantViolation e) => e.message,
            'message',
            contains('ended_at'),
          ),
        ),
      );
    });

    test('two open segments throw', () {
      expect(
        () => deriveSessionState(
          <Segment>[seg('s1', at(8, 0), null), seg('s2', at(9, 0), null)],
          null,
        ),
        throwsA(isA<InvariantViolation>()),
      );
    });
  });
}
