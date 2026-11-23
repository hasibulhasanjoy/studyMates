import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/stop_summary.dart';

int at(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 11, 10, hour, minute, second).millisecondsSinceEpoch;

Segment segment(int startHour, int startMinute, int? endHour, int? endMinute, [int startSecond = 0, int endSecond = 0]) => Segment(
  id: '$startHour:$startMinute',
  startAt: at(startHour, startMinute, startSecond),
  endAt: endHour == null ? null : at(endHour, endMinute!, endSecond),
);

void main() {
  group('buildStopSummary', () {
    test('running with two earlier pauses follows the UI dry run', () {
      final data = buildStopSummary(
        segments: [segment(8, 0, 8, 40), segment(9, 0, 9, 30), segment(9, 45, null, null)],
        stopAtMs: at(10, 15),
        minSessionSeconds: 60,
      );
      expect(data.activeDuration, const Duration(minutes: 100));
      expect(data.endedAtMs, at(10, 15));
      expect(data.pausedDuration, const Duration(minutes: 35));
      expect(data.isShort, isFalse);
    });

    test('paused stop ends at the last segment end', () {
      final data = buildStopSummary(
        segments: [segment(8, 0, 8, 40), segment(9, 0, 9, 30)],
        stopAtMs: at(10, 15),
        minSessionSeconds: 60,
      );
      expect(data.activeDuration, const Duration(minutes: 70));
      expect(data.endedAtMs, at(9, 30));
      expect(data.pausedDuration, const Duration(minutes: 20));
    });

    test('short active session is below the minimum', () {
      final data = buildStopSummary(
        segments: [segment(8, 0, null, null)],
        stopAtMs: at(8, 0, 30),
        minSessionSeconds: 60,
      );
      expect(data.activeDuration, const Duration(seconds: 30));
      expect(data.isShort, isTrue);
    });

    test('session exactly at minimum is not short', () {
      final data = buildStopSummary(
        segments: [segment(8, 0, null, null)],
        stopAtMs: at(8, 1),
        minSessionSeconds: 60,
      );
      expect(data.isShort, isFalse);
    });

    test('single segment has no paused time', () {
      final data = buildStopSummary(
        segments: [segment(8, 0, null, null)],
        stopAtMs: at(8, 30),
        minSessionSeconds: 60,
      );
      expect(data.activeDuration, const Duration(minutes: 30));
      expect(data.pausedDuration, Duration.zero);
    });

    test('uses the current minimum setting', () {
      final data = buildStopSummary(
        segments: [segment(8, 0, null, null)],
        stopAtMs: at(8, 0, 30),
        minSessionSeconds: 20,
      );
      expect(data.isShort, isFalse);
    });

    test('pausedSoFar counts the pause in progress', () {
      expect(
        pausedSoFar([segment(8, 0, 8, 40)], at(9, 0)),
        const Duration(minutes: 20),
      );
    });
  });
}
