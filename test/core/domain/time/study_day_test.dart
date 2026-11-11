import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';

import '../../../../test/support/tz_zone_rules.dart';

/// UTC epoch ms for the given UTC wall-clock fields.
int utcMs(
  int year,
  int month,
  int day, [
  int hour = 0,
  int minute = 0,
  int second = 0,
  int millisecond = 0,
]) {
  return DateTime.utc(
    year,
    month,
    day,
    hour,
    minute,
    second,
    millisecond,
  ).millisecondsSinceEpoch;
}

void main() {
  late ZoneRules utc;
  late ZoneRules dhaka;
  late ZoneRules newYork;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
    dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
    newYork = TzZoneRules(tz.getLocation('America/New_York'));
  });

  group('studyDayOf, day start 00:00 (spec §11 row 1)', () {
    test('Mon 9 Nov 23:00 UTC -> 2026-11-09', () {
      final DateOnly day = StudyDay.studyDayOf(
        utcMs(2026, 11, 9, 23, 0),
        0,
        utc,
      );
      expect(day, const DateOnly(2026, 11, 9));
    });
  });

  group(
    'studyDayOf, day start 04:00, zone UTC (spec §11 rows 2-4 + edges)',
    () {
      test('Tue 10 Nov 23:00 -> 2026-11-10', () {
        expect(
          StudyDay.studyDayOf(utcMs(2026, 11, 10, 23, 0), 240, utc),
          const DateOnly(2026, 11, 10),
        );
      });

      test('Wed 11 Nov 03:00 -> 2026-11-10 (before cutoff)', () {
        expect(
          StudyDay.studyDayOf(utcMs(2026, 11, 11, 3, 0), 240, utc),
          const DateOnly(2026, 11, 10),
        );
      });

      test('Wed 11 Nov 04:30 -> 2026-11-11 (after cutoff)', () {
        expect(
          StudyDay.studyDayOf(utcMs(2026, 11, 11, 4, 30), 240, utc),
          const DateOnly(2026, 11, 11),
        );
      });

      test(
        'Wed 11 Nov 04:00:00.000 exactly -> 2026-11-11 (boundary inclusive)',
        () {
          expect(
            StudyDay.studyDayOf(utcMs(2026, 11, 11, 4, 0, 0, 0), 240, utc),
            const DateOnly(2026, 11, 11),
          );
        },
      );

      test('Wed 11 Nov 03:59:59.999 -> 2026-11-10', () {
        expect(
          StudyDay.studyDayOf(utcMs(2026, 11, 11, 3, 59, 59, 999), 240, utc),
          const DateOnly(2026, 11, 10),
        );
      });
    },
  );

  group('studyDayOf, Asia/Dhaka, day start 04:00', () {
    test('2026-11-10T21:30Z (03:30 local) -> 2026-11-10', () {
      expect(
        StudyDay.studyDayOf(utcMs(2026, 11, 10, 21, 30), 240, dhaka),
        const DateOnly(2026, 11, 10),
      );
    });

    test('2026-11-10T22:00Z (04:00 local) -> 2026-11-11', () {
      expect(
        StudyDay.studyDayOf(utcMs(2026, 11, 10, 22, 0), 240, dhaka),
        const DateOnly(2026, 11, 11),
      );
    });
  });

  group('studyDayRange', () {
    test('Asia/Dhaka, 2026-11-11, day start 04:00', () {
      final ({int start, int end}) range = StudyDay.studyDayRange(
        const DateOnly(2026, 11, 11),
        240,
        dhaka,
      );
      expect(range.start, utcMs(2026, 11, 10, 22, 0));
      expect(range.end, utcMs(2026, 11, 11, 22, 0));
    });

    test('a session crossing the boundary maps wholly to its start day', () {
      // Starts 03:30 local, ends 05:00 local, day start 04:00, Dhaka.
      final int start = utcMs(2026, 11, 10, 21, 30); // 03:30 local Wed
      final int end = utcMs(2026, 11, 10, 23, 0); // 05:00 local Wed
      expect(
        StudyDay.studyDayOf(start, 240, dhaka),
        const DateOnly(2026, 11, 10),
      );
      expect(
        StudyDay.studyDayOf(end, 240, dhaka),
        const DateOnly(2026, 11, 11),
        reason:
            'the end falls on the next calendar day, but the session '
            'counts toward its start day only',
      );
    });

    test('same instant, different day start -> different study day', () {
      final int instant = utcMs(2026, 11, 10, 23, 0);
      expect(
        StudyDay.studyDayOf(instant, 0, utc),
        const DateOnly(2026, 11, 10),
      );
      expect(
        StudyDay.studyDayOf(instant, 240, utc),
        const DateOnly(2026, 11, 10),
      );
      // 02:00 on 2026-11-11 splits the two settings.
      final int early = utcMs(2026, 11, 11, 2, 0);
      expect(StudyDay.studyDayOf(early, 0, utc), const DateOnly(2026, 11, 11));
      expect(
        StudyDay.studyDayOf(early, 240, utc),
        const DateOnly(2026, 11, 10),
      );
    });

    test('DST spring forward: America/New_York 2026-03-08 is 23 hours', () {
      final ({int start, int end}) range = StudyDay.studyDayRange(
        const DateOnly(2026, 3, 8),
        0,
        newYork,
      );
      expect(range.start, utcMs(2026, 3, 8, 5, 0)); // midnight EST (UTC-5)
      expect(range.end, utcMs(2026, 3, 9, 4, 0)); // midnight EDT (UTC-4)
      expect(range.end - range.start, const Duration(hours: 23).inMilliseconds);
    });

    test('DST fall back: America/New_York 2026-11-01 is 25 hours', () {
      final ({int start, int end}) range = StudyDay.studyDayRange(
        const DateOnly(2026, 11, 1),
        0,
        newYork,
      );
      expect(range.start, utcMs(2026, 11, 1, 4, 0)); // midnight EDT (UTC-4)
      expect(range.end, utcMs(2026, 11, 2, 5, 0)); // midnight EST (UTC-5)
      expect(range.end - range.start, const Duration(hours: 25).inMilliseconds);
    });

    test('UTC day start 00:00 is a plain 24-hour day', () {
      final ({int start, int end}) range = StudyDay.studyDayRange(
        const DateOnly(2026, 11, 10),
        0,
        utc,
      );
      expect(range.start, utcMs(2026, 11, 10));
      expect(range.end, utcMs(2026, 11, 11));
    });

    test('contiguity across both DST transitions and odd day starts', () {
      final List<DateOnly> spring = <DateOnly>[
        for (int i = 0; i < 8; i++) const DateOnly(2026, 3, 5).addDays(i),
      ];
      final List<DateOnly> fall = <DateOnly>[
        for (int i = 0; i < 7; i++) const DateOnly(2026, 10, 29).addDays(i),
      ];
      for (final int dayStart in <int>[0, 90, 150]) {
        for (final (List<DateOnly> days, ZoneRules zone)
            in <(List<DateOnly>, ZoneRules)>[
              (spring, newYork),
              (fall, newYork),
              (spring, utc),
            ]) {
          for (int i = 0; i < days.length - 1; i++) {
            final ({int start, int end}) a = StudyDay.studyDayRange(
              days[i],
              dayStart,
              zone,
            );
            final ({int start, int end}) b = StudyDay.studyDayRange(
              days[i + 1],
              dayStart,
              zone,
            );
            expect(
              a.start,
              lessThan(a.end),
              reason: '${days[i]} dayStart $dayStart: start < end',
            );
            expect(
              a.end,
              b.start,
              reason:
                  '${days[i]} -> ${days[i + 1]} dayStart $dayStart: contiguous',
            );
          }
        }
      }
    });
  });
}
