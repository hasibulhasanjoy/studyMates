import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session_duration.dart';

int at(int hour, int minute) =>
    DateTime.utc(2026, 11, 11, hour, minute).millisecondsSinceEpoch;

Segment seg(String id, int start, int? end) =>
    Segment(id: id, startAt: start, endAt: end);

void main() {
  group('sessionDuration (I5)', () {
    test('1 segment 8:00-9:00 -> 60 min', () {
      final Duration d = sessionDuration(
        <Segment>[seg('s1', at(8, 0), at(9, 0))],
        at(10, 0),
      );
      expect(d, const Duration(minutes: 60));
    });

    test('2 segments 8:00-8:40, 9:00-9:30 -> 70 min', () {
      final Duration d = sessionDuration(
        <Segment>[
          seg('s1', at(8, 0), at(8, 40)),
          seg('s2', at(9, 0), at(9, 30)),
        ],
        at(10, 0),
      );
      expect(d, const Duration(minutes: 70));
    });

    test('3 segments (UI §6.1) -> 100 min', () {
      final Duration d = sessionDuration(
        <Segment>[
          seg('s1', at(8, 0), at(8, 40)),
          seg('s2', at(9, 0), at(9, 30)),
          seg('s3', at(9, 45), at(10, 15)),
        ],
        at(10, 0),
      );
      expect(d, const Duration(minutes: 100));
    });

    test('running: open segment counts up to now', () {
      // 8:00-8:40 closed, 9:00 open, now 9:20.
      final Duration d = sessionDuration(
        <Segment>[seg('s1', at(8, 0), at(8, 40)), seg('s2', at(9, 0), null)],
        at(9, 20),
      );
      expect(d, const Duration(minutes: 60));
    });

    test('running: elapsed uses now, not a stored counter', () {
      final List<Segment> segments =
          <Segment>[seg('s1', at(8, 0), at(8, 40)), seg('s2', at(9, 0), null)];
      final Duration d1 = sessionDuration(segments, at(9, 5));
      final Duration d2 = sessionDuration(segments, at(9, 30));
      expect(d1, const Duration(minutes: 45));
      expect(d2, const Duration(minutes: 70));
    });

    test('open segment with now < start clamps to 0', () {
      final Duration d = sessionDuration(
        <Segment>[seg('s1', at(9, 0), null)],
        at(8, 0),
      );
      expect(d, Duration.zero);
    });

    test('empty list is zero', () {
      expect(sessionDuration(<Segment>[], at(10, 0)), Duration.zero);
    });
  });

  group('pausedDuration', () {
    test('the 3-segment case has 35 min of pauses', () {
      // Gaps: 8:40-9:00 (20m) and 9:30-9:45 (15m).
      final Duration p = pausedDuration(
        <Segment>[
          seg('s1', at(8, 0), at(8, 40)),
          seg('s2', at(9, 0), at(9, 30)),
          seg('s3', at(9, 45), at(10, 15)),
        ],
        at(10, 15),
      );
      expect(p, const Duration(minutes: 35));
    });

    test('running session: paused is the gap before the open segment', () {
      final Duration p = pausedDuration(
        <Segment>[seg('s1', at(8, 0), at(8, 40)), seg('s2', at(9, 0), null)],
        at(9, 20),
      );
      expect(p, const Duration(minutes: 20));
    });

    test('single open segment has zero pause', () {
      expect(
        pausedDuration(<Segment>[seg('s1', at(8, 0), null)], at(9, 0)),
        Duration.zero,
      );
    });

    test('empty list is zero', () {
      expect(pausedDuration(<Segment>[], at(10, 0)), Duration.zero);
    });
  });
}
