import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/duration_format.dart';

void main() {
  group('formatDurationShort', () {
    final Map<int, String> cases = <int, String>{
      0: '0m', // 0s
      59: '0m', // 59s truncates down
      60: '1m',
      2400: '40m',
      3600: '1h 0m', // exact hour keeps the minutes part
      9000: '2h 30m',
      6000: '1h 40m',
    };

    cases.forEach((int seconds, String expected) {
      test('${seconds}s -> "$expected"', () {
        expect(formatDurationShort(Duration(seconds: seconds)), expected);
      });
    });

    test('truncates, never rounds (90s + 59s stays 1m)', () {
      expect(
        formatDurationShort(const Duration(minutes: 1, seconds: 59)),
        '1m',
      );
    });

    test('formats the total, not summed pre-rounded parts', () {
      // 30m + 30m must be 1h, not "0m" + "0m".
      final Duration total =
          const Duration(minutes: 30) + const Duration(minutes: 30);
      expect(formatDurationShort(total), '1h 0m');
    });

    test('negative clamps to zero', () {
      expect(formatDurationShort(const Duration(minutes: -5)), '0m');
    });
  });

  group('formatDurationClock', () {
    test('0 -> "00:00:00"', () {
      expect(formatDurationClock(Duration.zero), '00:00:00');
    });

    test('5045s -> "01:24:05"', () {
      expect(
        formatDurationClock(const Duration(seconds: 5045)),
        '01:24:05',
      );
    });

    test('100h -> "100:00:00" (hours exceed two digits)', () {
      expect(
        formatDurationClock(const Duration(hours: 100)),
        '100:00:00',
      );
    });

    test('pads minutes and seconds', () {
      expect(
        formatDurationClock(const Duration(hours: 2, minutes: 3, seconds: 4)),
        '02:03:04',
      );
    });

    test('negative clamps to zero', () {
      expect(formatDurationClock(const Duration(seconds: -1)), '00:00:00');
    });
  });
}
