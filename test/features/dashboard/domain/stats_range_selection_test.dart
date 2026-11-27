import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_range_selection.dart';

StatsSelection day(int y, int m, int d) =>
    StatsSelection(kind: StatsRangeKind.day, selectedDate: DateOnly(y, m, d));

StatsSelection week(int y, int m, int d) =>
    StatsSelection(kind: StatsRangeKind.week, selectedDate: DateOnly(y, m, d));

StatsSelection month(int y, int m, int d) =>
    StatsSelection(kind: StatsRangeKind.month, selectedDate: DateOnly(y, m, d));

void main() {
  group('range bounds', () {
    test('Day is the selected day twice', () {
      final StatsSelection s = day(2026, 11, 11);
      expect(s.rangeStartDate, const DateOnly(2026, 11, 11));
      expect(s.rangeEndDate, const DateOnly(2026, 11, 11));
    });

    test('Week is the seven days ending on the selection', () {
      final StatsSelection s = week(2026, 11, 11);
      expect(s.rangeStartDate, const DateOnly(2026, 11, 5));
      expect(s.rangeEndDate, const DateOnly(2026, 11, 11));
    });

    test('containsDate includes both range bounds', () {
      final StatsSelection weekRange = week(2026, 11, 11);
      expect(weekRange.containsDate(const DateOnly(2026, 11, 5)), isTrue);
      expect(weekRange.containsDate(const DateOnly(2026, 11, 8)), isTrue);
      expect(weekRange.containsDate(const DateOnly(2026, 11, 11)), isTrue);
      expect(weekRange.containsDate(const DateOnly(2026, 11, 4)), isFalse);
      expect(weekRange.containsDate(const DateOnly(2026, 11, 12)), isFalse);

      final StatsSelection monthRange = month(2026, 11, 20);
      expect(monthRange.containsDate(const DateOnly(2026, 11, 1)), isTrue);
      expect(monthRange.containsDate(const DateOnly(2026, 11, 30)), isTrue);
      expect(monthRange.containsDate(const DateOnly(2026, 10, 31)), isFalse);
      expect(monthRange.containsDate(const DateOnly(2026, 12, 1)), isFalse);
    });

    test('Month spans the whole calendar month of the selection', () {
      expect(month(2026, 11, 5).rangeStartDate, const DateOnly(2026, 11, 1));
      expect(month(2026, 11, 5).rangeEndDate, const DateOnly(2026, 11, 30));
      expect(month(2026, 2, 14).rangeEndDate, const DateOnly(2026, 2, 28));
      expect(month(2028, 2, 14).rangeEndDate, const DateOnly(2028, 2, 29));
    });
  });

  group('shifting', () {
    test('Day moves one calendar day in both directions', () {
      expect(
        day(2026, 11, 11).shifted(1).selectedDate,
        const DateOnly(2026, 11, 12),
      );
      expect(
        day(2026, 11, 11).shifted(-1).selectedDate,
        const DateOnly(2026, 11, 10),
      );
    });

    test('Week moves seven calendar days in both directions', () {
      expect(
        week(2026, 11, 11).shifted(1).selectedDate,
        const DateOnly(2026, 11, 18),
      );
      expect(
        week(2026, 11, 11).shifted(-1).selectedDate,
        const DateOnly(2026, 11, 4),
      );
    });

    test('Month moves one calendar month in both directions', () {
      expect(
        month(2026, 11, 11).shifted(1).selectedDate,
        const DateOnly(2026, 12, 11),
      );
      expect(
        month(2026, 11, 11).shifted(-1).selectedDate,
        const DateOnly(2026, 10, 11),
      );
    });

    test('Month clamps 31 Jan to 28 Feb in a non-leap year', () {
      expect(
        month(2027, 1, 31).shifted(1).selectedDate,
        const DateOnly(2027, 2, 28),
      );
    });

    test('Month clamps 31 Jan to 29 Feb in a leap year', () {
      expect(
        month(2028, 1, 31).shifted(1).selectedDate,
        const DateOnly(2028, 2, 29),
      );
    });

    test('Month clamps 31 Mar back to 28 Feb', () {
      expect(
        month(2027, 3, 31).shifted(-1).selectedDate,
        const DateOnly(2027, 2, 28),
      );
    });

    test('Day and Week roll over the year in both directions', () {
      expect(
        day(2026, 12, 31).shifted(1).selectedDate,
        const DateOnly(2027, 1, 1),
      );
      expect(
        day(2027, 1, 1).shifted(-1).selectedDate,
        const DateOnly(2026, 12, 31),
      );
      expect(
        week(2026, 12, 30).shifted(1).selectedDate,
        const DateOnly(2027, 1, 6),
      );
      expect(
        week(2027, 1, 6).shifted(-1).selectedDate,
        const DateOnly(2026, 12, 30),
      );
    });

    test('Month rolls over the year in both directions', () {
      expect(
        month(2026, 12, 15).shifted(1).selectedDate,
        const DateOnly(2027, 1, 15),
      );
      expect(
        month(2027, 1, 15).shifted(-1).selectedDate,
        const DateOnly(2026, 12, 15),
      );
    });

    test('shifts across the spring DST change stay on consecutive dates', () {
      // Europe/London springs forward on 29 March 2026.
      final StatsSelection saturday = day(2026, 3, 28);
      final StatsSelection sunday = saturday.shifted(1);
      final StatsSelection monday = sunday.shifted(1);
      expect(sunday.selectedDate, const DateOnly(2026, 3, 29));
      expect(monday.selectedDate, const DateOnly(2026, 3, 30));
      expect(monday.shifted(-2).selectedDate, saturday.selectedDate);
    });

    test('shifts across the autumn DST change stay on consecutive dates', () {
      // Europe/London falls back on 25 October 2026.
      final StatsSelection saturday = week(2026, 10, 24);
      final StatsSelection next = saturday.shifted(1);
      final StatsSelection back = next.shifted(-1);
      expect(next.selectedDate, const DateOnly(2026, 10, 31));
      expect(back.selectedDate, saturday.selectedDate);
    });
  });

  group('future guard', () {
    test('Day can go next only when the selected day is before today', () {
      const DateOnly today = DateOnly(2026, 11, 11);
      expect(day(2026, 11, 11).canGoNext(today), isFalse);
      expect(day(2026, 11, 10).canGoNext(today), isTrue);
      expect(day(2026, 11, 12).canGoNext(today), isFalse);
    });

    test('Week can go next only when its end is before today', () {
      const DateOnly today = DateOnly(2026, 11, 11);
      expect(week(2026, 11, 11).canGoNext(today), isFalse);
      expect(week(2026, 11, 10).canGoNext(today), isTrue);
      expect(week(2026, 11, 12).canGoNext(today), isFalse);
    });

    test('Month can go next only when the month is before today', () {
      const DateOnly today = DateOnly(2026, 11, 11);
      expect(month(2026, 11, 1).canGoNext(today), isFalse);
      expect(month(2026, 11, 30).canGoNext(today), isFalse);
      expect(month(2026, 10, 20).canGoNext(today), isTrue);
      expect(month(2026, 12, 1).canGoNext(today), isFalse);
    });
  });

  group('clamping and mode changes', () {
    test('clampedTo pulls a future date back to today and keeps the mode', () {
      const DateOnly today = DateOnly(2026, 11, 11);
      final StatsSelection clamped = week(2026, 11, 20).clampedTo(today);
      expect(clamped.kind, StatsRangeKind.week);
      expect(clamped.selectedDate, today);
    });

    test('clampedTo returns an equal instance for today and the past', () {
      const DateOnly today = DateOnly(2026, 11, 11);
      expect(day(2026, 11, 11).clampedTo(today), day(2026, 11, 11));
      expect(day(2026, 11, 10).clampedTo(today), day(2026, 11, 10));
    });

    test('withMode keeps the selected date', () {
      final StatsSelection selection = day(2026, 11, 11);
      expect(selection.withMode(StatsRangeKind.week).kind, StatsRangeKind.week);
      expect(
        selection.withMode(StatsRangeKind.month).selectedDate,
        const DateOnly(2026, 11, 11),
      );
    });
  });

  test('value equality and hashCode', () {
    expect(week(2026, 11, 11), week(2026, 11, 11));
    expect(week(2026, 11, 11).hashCode, week(2026, 11, 11).hashCode);
    expect(week(2026, 11, 11), isNot(day(2026, 11, 11)));
    expect(week(2026, 11, 11), isNot(week(2026, 11, 12)));
  });
}
