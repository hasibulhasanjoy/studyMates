import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/logs/presentation/session_detail_formatters.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../support/tz_zone_rules.dart';

void main() {
  late TzZoneRules zone;

  setUpAll(() {
    tzdata.initializeTimeZones();
    zone = TzZoneRules(tz.UTC);
  });

  int at(int day, int hour, int minute) =>
      zone.fromWallClock(DateOnly(2026, 11, day), hour * 60 + minute);

  group('formatSegmentRow', () {
    test('formats a segment on the first calendar date without a prefix', () {
      final DateTime firstDate = DateTime.utc(2026, 11, 10);
      expect(
        formatSegmentRow(
          startMs: at(10, 8, 0),
          endMs: at(10, 8, 40),
          zone: zone,
          firstDate: firstDate,
        ),
        '8:00 → 8:40 (40m)',
      );
    });

    test('prefixes a segment on a different calendar date', () {
      final DateTime firstDate = DateTime.utc(2026, 11, 10);
      expect(
        formatSegmentRow(
          startMs: at(11, 0, 5),
          endMs: at(11, 0, 40),
          zone: zone,
          firstDate: firstDate,
        ),
        'Wed 11 Nov 0:05 → 0:40 (35m)',
      );
    });

    test('a long segment uses hours and minutes', () {
      expect(
        formatSegmentRow(
          startMs: at(10, 8, 0),
          endMs: at(10, 9, 5),
          zone: zone,
          firstDate: DateTime.utc(2026, 11, 10),
        ),
        '8:00 → 9:05 (1h 5m)',
      );
    });
  });

  group('formatSegmentDuration', () {
    test('formats a normal duration in parentheses', () {
      expect(formatSegmentDuration(40 * 60 * 1000), '(40m)');
    });

    test('a zero or negative duration renders (0m)', () {
      expect(formatSegmentDuration(0), '(0m)');
      expect(formatSegmentDuration(-5000), '(0m)');
    });
  });

  group('formatSegmentsSummary', () {
    test('uses the plural and the D15 shape', () {
      expect(
        formatSegmentsSummary(
          count: 3,
          startMs: at(10, 8, 0),
          endMs: at(10, 10, 15),
          zone: zone,
        ),
        '3 segments · 8:00 – 10:15',
      );
    });

    test('uses the singular for one segment', () {
      expect(
        formatSegmentsSummary(
          count: 1,
          startMs: at(10, 8, 0),
          endMs: at(10, 8, 40),
          zone: zone,
        ),
        '1 segment · 8:00 – 8:40',
      );
    });
  });

  test('formatFieldDate renders the short date', () {
    expect(formatFieldDate(const DateOnly(2026, 11, 10)), 'Tue 10 Nov');
  });

  test('formatFieldTime is 24-hour and unpadded in the hour', () {
    expect(formatFieldTime(8 * 60), '8:00');
    expect(formatFieldTime(5), '0:05');
    expect(formatFieldTime(23 * 60 + 59), '23:59');
  });

  test('formatStudyDate uses the short weekday', () {
    expect(formatStudyDate(DateTime.utc(2026, 11, 10)), 'Tue 10 Nov');
  });

  test('formatStudyDayShift matches the spec copy', () {
    expect(formatStudyDayShift(DateTime.utc(2026, 11, 10)), 'Moves to Tue 10 Nov');
  });
}
