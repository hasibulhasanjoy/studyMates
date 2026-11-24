import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/logs/domain/study_day_shift.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../support/tz_zone_rules.dart';

/// UTC epoch milliseconds for a wall-clock time in [zone].
int wall(ZoneRules zone, int year, int month, int day, int hour, int minute) {
  return zone.fromWallClock(
    _date(year, month, day),
    hour * 60 + minute,
  );
}

void main() {
  late TzZoneRules utc;
  late TzZoneRules dhaka;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
    dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
  });

  test('an unchanged study day returns null', () {
    expect(
      studyDayShift(
        originalFirstStartMs: wall(utc, 2026, 11, 10, 8, 0),
        draftFirstStartMs: wall(utc, 2026, 11, 10, 9, 30),
        dayStartMinutes: 0,
        zone: utc,
      ),
      isNull,
    );
  });

  test('day start 00:00: crossing midnight changes the study date', () {
    final DateTime? shift = studyDayShift(
      originalFirstStartMs: wall(utc, 2026, 11, 9, 23, 30),
      draftFirstStartMs: wall(utc, 2026, 11, 10, 0, 30),
      dayStartMinutes: 0,
      zone: utc,
    );
    expect(shift, DateTime.utc(2026, 11, 10));
  });

  test('day start 04:00: 05:00 moved to 03:00 shifts to the previous date',
      () {
    final DateTime? shift = studyDayShift(
      originalFirstStartMs: wall(utc, 2026, 11, 10, 5, 0),
      draftFirstStartMs: wall(utc, 2026, 11, 10, 3, 0),
      dayStartMinutes: 4 * 60,
      zone: utc,
    );
    expect(shift, DateTime.utc(2026, 11, 9));
  });

  test('day start 04:00: 03:00 moved to 05:00 shifts to the next date', () {
    final DateTime? shift = studyDayShift(
      originalFirstStartMs: wall(utc, 2026, 11, 10, 3, 0),
      draftFirstStartMs: wall(utc, 2026, 11, 10, 5, 0),
      dayStartMinutes: 4 * 60,
      zone: utc,
    );
    expect(shift, DateTime.utc(2026, 11, 10));
  });

  test('a non-UTC zone attributes the shift in its own wall clock', () {
    // 2026-11-10 01:00 in Dhaka is 19:00 UTC on 9 Nov. Moving it to 05:00
    // local keeps the same Dhaka date but crosses the 04:00 boundary.
    final DateTime? shift = studyDayShift(
      originalFirstStartMs: wall(dhaka, 2026, 11, 10, 1, 0),
      draftFirstStartMs: wall(dhaka, 2026, 11, 10, 5, 0),
      dayStartMinutes: 4 * 60,
      zone: dhaka,
    );
    expect(shift, DateTime.utc(2026, 11, 10));
  });

  test('the local date of an instant in Dhaka differs from UTC', () {
    // 2026-11-10 02:00 Dhaka = 2026-11-09 20:00 UTC. With day start 00:00
    // the study date is 10 Nov in Dhaka but 9 Nov in UTC.
    final int instant = wall(dhaka, 2026, 11, 10, 2, 0);
    expect(
      studyDayShift(
        originalFirstStartMs: instant,
        draftFirstStartMs: wall(utc, 2026, 11, 10, 2, 0),
        dayStartMinutes: 0,
        zone: dhaka,
      ),
      isNull,
    );
    expect(
      studyDayShift(
        originalFirstStartMs: instant,
        draftFirstStartMs: wall(utc, 2026, 11, 10, 2, 0),
        dayStartMinutes: 0,
        zone: utc,
      ),
      DateTime.utc(2026, 11, 10),
    );
  });
}

DateOnly _date(int year, int month, int day) => DateOnly(year, month, day);
