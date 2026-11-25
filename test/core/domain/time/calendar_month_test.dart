import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/calendar_month.dart';
import 'package:studymates/core/domain/time/date_only.dart';

void main() {
  group('CalendarMonth', () {
    test('isLeapYear follows the Gregorian rule', () {
      expect(CalendarMonth.isLeapYear(2024), isTrue);
      expect(CalendarMonth.isLeapYear(2028), isTrue);
      expect(CalendarMonth.isLeapYear(2000), isTrue);
      expect(CalendarMonth.isLeapYear(2026), isFalse);
      expect(CalendarMonth.isLeapYear(1900), isFalse);
      expect(CalendarMonth.isLeapYear(2100), isFalse);
    });

    test('daysInMonth covers 28, 29, 30 and 31', () {
      expect(CalendarMonth.daysInMonth(2026, 2), 28);
      expect(CalendarMonth.daysInMonth(2028, 2), 29);
      expect(CalendarMonth.daysInMonth(2026, 4), 30);
      expect(CalendarMonth.daysInMonth(2026, 1), 31);
      expect(CalendarMonth.daysInMonth(2026, 12), 31);
    });

    test('firstOfMonth and lastOfMonth', () {
      expect(
        CalendarMonth.firstOfMonth(const DateOnly(2026, 11, 18)),
        const DateOnly(2026, 11, 1),
      );
      expect(
        CalendarMonth.lastOfMonth(const DateOnly(2026, 11, 18)),
        const DateOnly(2026, 11, 30),
      );
      expect(
        CalendarMonth.lastOfMonth(const DateOnly(2028, 2, 3)),
        const DateOnly(2028, 2, 29),
      );
      expect(
        CalendarMonth.lastOfMonth(const DateOnly(2026, 12, 31)),
        const DateOnly(2026, 12, 31),
      );
    });

    test('addMonthsClamped clamps 31 Jan to 28 Feb', () {
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2026, 1, 31), 1),
        const DateOnly(2026, 2, 28),
      );
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2028, 1, 31), 1),
        const DateOnly(2028, 2, 29),
      );
    });

    test('addMonthsClamped keeps the day when the target month allows it', () {
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2026, 1, 15), 1),
        const DateOnly(2026, 2, 15),
      );
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2028, 2, 29), 1),
        const DateOnly(2028, 3, 29),
      );
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2026, 11, 9), 0),
        const DateOnly(2026, 11, 9),
      );
    });

    test('addMonthsClamped walks backwards across a year boundary', () {
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2026, 3, 31), -1),
        const DateOnly(2026, 2, 28),
      );
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2027, 1, 31), -1),
        const DateOnly(2026, 12, 31),
      );
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2026, 1, 15), -1),
        const DateOnly(2025, 12, 15),
      );
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2026, 1, 15), -13),
        const DateOnly(2024, 12, 15),
      );
    });

    test('addMonthsClamped handles leap-year February going forward', () {
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2027, 2, 28), 12),
        const DateOnly(2028, 2, 28),
      );
      expect(
        CalendarMonth.addMonthsClamped(const DateOnly(2028, 2, 29), 12),
        const DateOnly(2029, 2, 28),
      );
    });
  });
}
