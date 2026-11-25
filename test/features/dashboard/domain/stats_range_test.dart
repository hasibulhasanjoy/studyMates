import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';

import '../../../support/tz_zone_rules.dart';

const DateOnly nov12 = DateOnly(2026, 11, 12);

void main() {
  group('StatsRangeResolver', () {
    late TzZoneRules dhaka;
    late TzZoneRules newYork;

    setUpAll(() {
      tzdata.initializeTimeZones();
      dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
      newYork = TzZoneRules(tz.getLocation('America/New_York'));
    });

    group('Day', () {
      test('is exactly the selected study day', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.day,
          selectedDate: nov12,
          dayStartMinutes: 0,
          zone: dhaka,
        );

        expect(w.kind, StatsRangeKind.day);
        expect(w.selectedDate, nov12);
        expect(w.firstDay, nov12);
        expect(w.lastDay, nov12);
        expect(w.days, [nov12]);
        expect(w.dayCount, 1);
        expect(w.startMs, dhaka.fromWallClock(nov12, 0));
        expect(w.endMs, dhaka.fromWallClock(const DateOnly(2026, 11, 13), 0));
        expect(
          w.endMs - w.startMs,
          const Duration(hours: 24).inMilliseconds,
        );
      });

      test('day start 04:00 shifts both instants', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.day,
          selectedDate: nov12,
          dayStartMinutes: 4 * 60,
          zone: dhaka,
        );

        expect(w.startMs, dhaka.fromWallClock(nov12, 4 * 60));
        expect(
          w.endMs,
          dhaka.fromWallClock(const DateOnly(2026, 11, 13), 4 * 60),
        );
        expect(w.dayCount, 1);
      });
    });

    group('Week', () {
      test('is 7 study days ending on the selected date', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: nov12,
          dayStartMinutes: 0,
          zone: dhaka,
        );

        expect(w.firstDay, const DateOnly(2026, 11, 6));
        expect(w.lastDay, nov12);
        expect(w.days, hasLength(7));
        expect(w.dayCount, 7);
        expect(w.days.first, const DateOnly(2026, 11, 6));
        expect(w.days.last, nov12);
        expect(
          w.days,
          [
            const DateOnly(2026, 11, 6),
            const DateOnly(2026, 11, 7),
            const DateOnly(2026, 11, 8),
            const DateOnly(2026, 11, 9),
            const DateOnly(2026, 11, 10),
            const DateOnly(2026, 11, 11),
            nov12,
          ],
        );
        expect(w.startMs, dhaka.fromWallClock(w.firstDay, 0));
        expect(
          w.endMs,
          dhaka.fromWallClock(const DateOnly(2026, 11, 13), 0),
        );
      });

      test('crosses a month boundary', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: const DateOnly(2026, 12, 2),
          dayStartMinutes: 0,
          zone: dhaka,
        );

        expect(w.firstDay, const DateOnly(2026, 11, 26));
        expect(w.lastDay, const DateOnly(2026, 12, 2));
        expect(w.days, hasLength(7));
      });

      test('crosses a year boundary', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: const DateOnly(2026, 1, 3),
          dayStartMinutes: 0,
          zone: dhaka,
        );

        expect(w.firstDay, const DateOnly(2025, 12, 28));
        expect(w.lastDay, const DateOnly(2026, 1, 3));
        expect(w.days, hasLength(7));
      });

      test('a 04:00 week ends at the end of its last study day', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: nov12,
          dayStartMinutes: 4 * 60,
          zone: dhaka,
        );

        expect(w.startMs, dhaka.fromWallClock(w.firstDay, 4 * 60));
        expect(
          w.endMs,
          dhaka.fromWallClock(const DateOnly(2026, 11, 13), 4 * 60),
        );
      });
    });

    group('Month', () {
      test('28 days: February 2026', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: const DateOnly(2026, 2, 14),
          dayStartMinutes: 0,
          zone: dhaka,
        );

        expect(w.firstDay, const DateOnly(2026, 2, 1));
        expect(w.lastDay, const DateOnly(2026, 2, 28));
        expect(w.days, hasLength(28));
      });

      test('29 days: leap February 2028', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: const DateOnly(2028, 2, 14),
          dayStartMinutes: 0,
          zone: dhaka,
        );

        expect(w.firstDay, const DateOnly(2028, 2, 1));
        expect(w.lastDay, const DateOnly(2028, 2, 29));
        expect(w.days, hasLength(29));
      });

      test('30 days: April 2026', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: const DateOnly(2026, 4, 30),
          dayStartMinutes: 0,
          zone: dhaka,
        );

        expect(w.firstDay, const DateOnly(2026, 4, 1));
        expect(w.lastDay, const DateOnly(2026, 4, 30));
        expect(w.days, hasLength(30));
      });

      test('31 days: January 2026', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: const DateOnly(2026, 1, 31),
          dayStartMinutes: 0,
          zone: dhaka,
        );

        expect(w.firstDay, const DateOnly(2026, 1, 1));
        expect(w.lastDay, const DateOnly(2026, 1, 31));
        expect(w.days, hasLength(31));
      });

      test('a 04:00 month starts and ends at the day-start minute', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: const DateOnly(2026, 11, 12),
          dayStartMinutes: 4 * 60,
          zone: dhaka,
        );

        expect(
          w.startMs,
          dhaka.fromWallClock(const DateOnly(2026, 11, 1), 4 * 60),
        );
        expect(
          w.endMs,
          dhaka.fromWallClock(const DateOnly(2026, 12, 1), 4 * 60),
        );
      });
    });

    group('adjacent windows have no gap and no overlap', () {
      void expectContiguous(
        StatsRangeWindow previous,
        StatsRangeWindow next,
      ) {
        expect(previous.endMs, next.startMs);
      }

      test('day -> next day', () {
        final StatsRangeWindow current = StatsRangeResolver.resolve(
          kind: StatsRangeKind.day,
          selectedDate: const DateOnly(2026, 12, 31),
          dayStartMinutes: 4 * 60,
          zone: dhaka,
        );
        final StatsRangeWindow next = StatsRangeResolver.resolve(
          kind: StatsRangeKind.day,
          selectedDate: StatsRangeResolver.shift(
            StatsRangeKind.day,
            current.selectedDate,
            1,
          ),
          dayStartMinutes: 4 * 60,
          zone: dhaka,
        );
        expectContiguous(current, next);
        expect(next.firstDay, const DateOnly(2027, 1, 1));
      });

      test('week -> next week', () {
        final StatsRangeWindow current = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: const DateOnly(2027, 1, 3),
          dayStartMinutes: 0,
          zone: newYork,
        );
        final StatsRangeWindow next = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: StatsRangeResolver.shift(
            StatsRangeKind.week,
            current.selectedDate,
            1,
          ),
          dayStartMinutes: 0,
          zone: newYork,
        );
        expectContiguous(current, next);
        expect(next.firstDay, const DateOnly(2027, 1, 4));
      });

      test('month -> next month across a year change', () {
        final StatsRangeWindow current = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: const DateOnly(2026, 12, 15),
          dayStartMinutes: 0,
          zone: dhaka,
        );
        final StatsRangeWindow next = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: StatsRangeResolver.shift(
            StatsRangeKind.month,
            current.selectedDate,
            1,
          ),
          dayStartMinutes: 0,
          zone: dhaka,
        );
        expectContiguous(current, next);
        expect(next.firstDay, const DateOnly(2027, 1, 1));
      });

      test('month -> previous month', () {
        final StatsRangeWindow current = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: const DateOnly(2026, 11, 15),
          dayStartMinutes: 0,
          zone: dhaka,
        );
        final StatsRangeWindow previous = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: StatsRangeResolver.shift(
            StatsRangeKind.month,
            current.selectedDate,
            -1,
          ),
          dayStartMinutes: 0,
          zone: dhaka,
        );
        expect(previous.endMs, current.startMs);
        expect(previous.firstDay, const DateOnly(2026, 10, 1));
      });
    });

    group('daylight saving', () {
      test('spring-forward day is 23 hours', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.day,
          selectedDate: const DateOnly(2026, 3, 8),
          dayStartMinutes: 0,
          zone: newYork,
        );

        expect(
          w.endMs - w.startMs,
          const Duration(hours: 23).inMilliseconds,
        );
      });

      test('spring-forward week is 167 hours with 7 days', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: const DateOnly(2026, 3, 8),
          dayStartMinutes: 0,
          zone: newYork,
        );

        expect(w.days, hasLength(7));
        expect(w.firstDay, const DateOnly(2026, 3, 2));
        expect(
          w.endMs - w.startMs,
          const Duration(hours: 167).inMilliseconds,
        );
      });

      test('fall-back day is 25 hours', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.day,
          selectedDate: const DateOnly(2026, 11, 1),
          dayStartMinutes: 0,
          zone: newYork,
        );

        expect(
          w.endMs - w.startMs,
          const Duration(hours: 25).inMilliseconds,
        );
      });

      test('fall-back week is 169 hours with 7 days', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: const DateOnly(2026, 11, 1),
          dayStartMinutes: 0,
          zone: newYork,
        );

        expect(w.days, hasLength(7));
        expect(
          w.endMs - w.startMs,
          const Duration(hours: 169).inMilliseconds,
        );
      });

      test('a month containing a DST change is still the month length', () {
        final StatsRangeWindow march = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: const DateOnly(2026, 3, 15),
          dayStartMinutes: 0,
          zone: newYork,
        );
        expect(march.days, hasLength(31));
        expect(
          march.endMs - march.startMs,
          const Duration(hours: 31 * 24 - 1).inMilliseconds,
        );

        final StatsRangeWindow november = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: const DateOnly(2026, 11, 15),
          dayStartMinutes: 0,
          zone: newYork,
        );
        expect(november.days, hasLength(30));
        expect(
          november.endMs - november.startMs,
          const Duration(hours: 30 * 24 + 1).inMilliseconds,
        );
      });

      test('a non-DST zone keeps exact 24-hour days', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: nov12,
          dayStartMinutes: 0,
          zone: dhaka,
        );
        expect(
          w.endMs - w.startMs,
          const Duration(hours: 7 * 24).inMilliseconds,
        );
      });
    });

    group('shift', () {
      test('day +/- 1', () {
        expect(
          StatsRangeResolver.shift(StatsRangeKind.day, nov12, 1),
          const DateOnly(2026, 11, 13),
        );
        expect(
          StatsRangeResolver.shift(StatsRangeKind.day, nov12, -1),
          const DateOnly(2026, 11, 11),
        );
        expect(
          StatsRangeResolver.shift(
            StatsRangeKind.day,
            const DateOnly(2026, 11, 1),
            -1,
          ),
          const DateOnly(2026, 10, 31),
        );
      });

      test('week +/- 7 days', () {
        expect(
          StatsRangeResolver.shift(StatsRangeKind.week, nov12, 1),
          const DateOnly(2026, 11, 19),
        );
        expect(
          StatsRangeResolver.shift(StatsRangeKind.week, nov12, -1),
          const DateOnly(2026, 11, 5),
        );
        expect(
          StatsRangeResolver.shift(
            StatsRangeKind.week,
            const DateOnly(2026, 1, 3),
            -1,
          ),
          const DateOnly(2025, 12, 27),
        );
      });

      test('month +/- 1 clamps the day to the target month', () {
        expect(
          StatsRangeResolver.shift(
            StatsRangeKind.month,
            const DateOnly(2026, 1, 31),
            1,
          ),
          const DateOnly(2026, 2, 28),
        );
        expect(
          StatsRangeResolver.shift(
            StatsRangeKind.month,
            const DateOnly(2028, 1, 31),
            1,
          ),
          const DateOnly(2028, 2, 29),
        );
        expect(
          StatsRangeResolver.shift(
            StatsRangeKind.month,
            const DateOnly(2028, 2, 29),
            1,
          ),
          const DateOnly(2028, 3, 29),
        );
        expect(
          StatsRangeResolver.shift(
            StatsRangeKind.month,
            const DateOnly(2026, 3, 31),
            -1,
          ),
          const DateOnly(2026, 2, 28),
        );
      });

      test('month +/- 1 crosses year ends', () {
        expect(
          StatsRangeResolver.shift(
            StatsRangeKind.month,
            const DateOnly(2026, 12, 31),
            1,
          ),
          const DateOnly(2027, 1, 31),
        );
        expect(
          StatsRangeResolver.shift(
            StatsRangeKind.month,
            const DateOnly(2027, 1, 15),
            -1,
          ),
          const DateOnly(2026, 12, 15),
        );
      });

      test('steps 0 returns the same date', () {
        expect(StatsRangeResolver.shift(StatsRangeKind.day, nov12, 0), nov12);
        expect(
          StatsRangeResolver.shift(StatsRangeKind.week, nov12, 0),
          nov12,
        );
        expect(
          StatsRangeResolver.shift(StatsRangeKind.month, nov12, 0),
          nov12,
        );
      });
    });

    group('value semantics', () {
      test('equal windows are equal and share a hashCode', () {
        final StatsRangeWindow a = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: nov12,
          dayStartMinutes: 0,
          zone: dhaka,
        );
        final StatsRangeWindow b = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: nov12,
          dayStartMinutes: 0,
          zone: dhaka,
        );

        expect(a, b);
        expect(a.hashCode, b.hashCode);
      });

      test('a different kind, date or day start is not equal', () {
        final StatsRangeWindow base = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: nov12,
          dayStartMinutes: 0,
          zone: dhaka,
        );
        final StatsRangeWindow otherKind = StatsRangeResolver.resolve(
          kind: StatsRangeKind.month,
          selectedDate: nov12,
          dayStartMinutes: 0,
          zone: dhaka,
        );
        final StatsRangeWindow otherDate = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: const DateOnly(2026, 11, 11),
          dayStartMinutes: 0,
          zone: dhaka,
        );
        final StatsRangeWindow otherDayStart = StatsRangeResolver.resolve(
          kind: StatsRangeKind.week,
          selectedDate: nov12,
          dayStartMinutes: 4 * 60,
          zone: dhaka,
        );

        expect(base, isNot(otherKind));
        expect(base, isNot(otherDate));
        expect(base, isNot(otherDayStart));
      });

      test('days is unmodifiable', () {
        final StatsRangeWindow w = StatsRangeResolver.resolve(
          kind: StatsRangeKind.day,
          selectedDate: nov12,
          dayStartMinutes: 0,
          zone: dhaka,
        );
        expect(
          () => w.days.add(const DateOnly(2026, 11, 13)),
          throwsUnsupportedError,
        );
      });
    });
  });
}
