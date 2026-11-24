import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/time/minute_precision.dart';

void main() {
  group('floorToMinuteMs', () {
    test('leaves an exact minute untouched', () {
      final DateTime at = DateTime(2026, 11, 10, 8, 40);
      expect(floorToMinuteMs(at.millisecondsSinceEpoch), at.millisecondsSinceEpoch);
    });

    test('zeroes seconds and milliseconds', () {
      final DateTime at = DateTime(2026, 11, 10, 8, 40, 37, 512);
      final DateTime floored = DateTime.fromMillisecondsSinceEpoch(
        floorToMinuteMs(at.millisecondsSinceEpoch),
      );
      expect(floored, DateTime(2026, 11, 10, 8, 40));
      expect(floored.second, 0);
      expect(floored.millisecond, 0);
    });

    test('floors before the epoch instead of truncating toward zero', () {
      expect(floorToMinuteMs(-1), -kMillisecondsPerMinute);
      expect(floorToMinuteMs(-60000), -60000);
    });
  });

  group('truncateToMinute', () {
    test('zeroes seconds and milliseconds', () {
      final DateTime value = truncateToMinute(
        DateTime(2026, 11, 10, 23, 59, 59, 999),
      );
      expect(value, DateTime(2026, 11, 10, 23, 59));
      expect(value.second, 0);
      expect(value.millisecond, 0);
    });

    test('keeps the UTC flag of the input', () {
      final DateTime value = truncateToMinute(
        DateTime.utc(2026, 11, 10, 0, 5, 30),
      );
      expect(value.isUtc, isTrue);
      expect(value, DateTime.utc(2026, 11, 10, 0, 5));
    });
  });

  group('combineDateAndTimeToMinute', () {
    test('combines date and time with zero seconds', () {
      final DateTime value = combineDateAndTimeToMinute(
        DateTime(2026, 11, 10, 21, 45),
        hour: 8,
        minute: 5,
      );
      expect(value, DateTime(2026, 11, 10, 8, 5));
      expect(value.second, 0);
      expect(value.millisecond, 0);
    });

    test('handles midnight edges', () {
      expect(
        combineDateAndTimeToMinute(DateTime(2026, 11, 10), hour: 0, minute: 0),
        DateTime(2026, 11, 10),
      );
      expect(
        combineDateAndTimeToMinute(
          DateTime(2026, 11, 10),
          hour: 23,
          minute: 59,
        ),
        DateTime(2026, 11, 10, 23, 59),
      );
    });
  });
}
