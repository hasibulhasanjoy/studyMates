import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/features/recovery/presentation/pending_banner_text.dart';

import '../../../support/tz_zone_rules.dart';

int _utcMs(int year, int month, int day, int hour, int minute) =>
    DateTime.utc(year, month, day, hour, minute).millisecondsSinceEpoch;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  final TzZoneRules utc = TzZoneRules(tz.UTC);

  test('formats an evening start in 12-hour time', () {
    expect(
      pendingBannerTitle(_utcMs(2026, 11, 10, 20, 0), utc),
      'Unfinished session from Tue 10 Nov, 8:00 PM',
    );
  });

  test('midnight is 12:00 AM', () {
    expect(
      pendingBannerTitle(_utcMs(2026, 11, 11, 0, 0), utc),
      'Unfinished session from Wed 11 Nov, 12:00 AM',
    );
  });

  test('noon is 12:00 PM', () {
    expect(
      pendingBannerTitle(_utcMs(2026, 11, 11, 12, 0), utc),
      'Unfinished session from Wed 11 Nov, 12:00 PM',
    );
  });

  test('converts a non-UTC zone before formatting', () {
    final TzZoneRules newYork = TzZoneRules(tz.getLocation('America/New_York'));
    expect(
      pendingBannerTitle(_utcMs(2026, 11, 11, 1, 0), newYork),
      'Unfinished session from Tue 10 Nov, 8:00 PM',
    );
  });

  test('handles a DST start date', () {
    final TzZoneRules newYork = TzZoneRules(tz.getLocation('America/New_York'));
    // 2026-03-08 02:00 local springs forward to 03:00 (UTC-5 -> UTC-4).
    expect(
      pendingBannerTitle(_utcMs(2026, 3, 8, 7, 30), newYork),
      'Unfinished session from Sun 8 Mar, 3:30 AM',
    );
  });

  test('handles a DST end date', () {
    final TzZoneRules newYork = TzZoneRules(tz.getLocation('America/New_York'));
    // 2026-11-01 02:00 local falls back to 01:00 (UTC-4 -> UTC-5).
    expect(
      pendingBannerTitle(_utcMs(2026, 11, 1, 6, 30), newYork),
      'Unfinished session from Sun 1 Nov, 1:30 AM',
    );
  });
}
