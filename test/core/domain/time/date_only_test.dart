import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/date_only.dart';

void main() {
  group('DateOnly', () {
    test('fields, toString as ISO yyyy-MM-dd', () {
      const DateOnly d = DateOnly(2026, 11, 9);
      expect(d.year, 2026);
      expect(d.month, 11);
      expect(d.day, 9);
      expect(d.toString(), '2026-11-09');
    });

    test('weekday is ISO: 1 = Monday .. 7 = Sunday', () {
      // 2026-11-09 is a Monday.
      expect(const DateOnly(2026, 11, 9).weekday, 1);
      expect(const DateOnly(2026, 11, 15).weekday, 7);
    });

    test('equality and hashCode', () {
      const DateOnly a = DateOnly(2026, 11, 9);
      const DateOnly b = DateOnly(2026, 11, 9);
      const DateOnly c = DateOnly(2026, 11, 10);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });

    test('compareTo orders by year, month, day', () {
      const DateOnly a = DateOnly(2026, 11, 9);
      const DateOnly b = DateOnly(2026, 11, 10);
      const DateOnly c = DateOnly(2026, 12, 1);
      const DateOnly d = DateOnly(2027, 1, 1);
      expect(a.compareTo(a), 0);
      expect(a.compareTo(b), isNegative);
      expect(b.compareTo(a), isPositive);
      expect(b.compareTo(c), isNegative);
      expect(c.compareTo(d), isNegative);
      expect(a < b, isTrue);
      expect(b > a, isTrue);
      expect(a <= a, isTrue);
      expect(b >= c, isFalse);
    });

    test('addDays across a month end', () {
      expect(
        const DateOnly(2026, 2, 28).addDays(1),
        const DateOnly(2026, 3, 1),
      );
      expect(
        const DateOnly(2026, 3, 1).addDays(-1),
        const DateOnly(2026, 2, 28),
      );
    });

    test('addDays across a year end', () {
      expect(
        const DateOnly(2026, 12, 31).addDays(1),
        const DateOnly(2027, 1, 1),
      );
      expect(
        const DateOnly(2027, 1, 1).addDays(-1),
        const DateOnly(2026, 12, 31),
      );
    });

    test('addDays across the US daylight-saving dates (UTC math is immune)', () {
      // 2026-03-08 is the US spring-forward day; 2026-11-01 the fall-back day.
      expect(const DateOnly(2026, 3, 7).addDays(1), const DateOnly(2026, 3, 8));
      expect(const DateOnly(2026, 3, 8).addDays(1), const DateOnly(2026, 3, 9));
      expect(
        const DateOnly(2026, 10, 31).addDays(1),
        const DateOnly(2026, 11, 1),
      );
      expect(
        const DateOnly(2026, 11, 1).addDays(1),
        const DateOnly(2026, 11, 2),
      );
    });

    test('fromWallClock takes only the calendar fields', () {
      final DateTime wall = DateTime.utc(2026, 11, 9, 23, 30, 5, 123);
      expect(DateOnly.fromWallClock(wall), const DateOnly(2026, 11, 9));
      final DateTime local = DateTime(2027, 1, 2, 3, 4);
      expect(DateOnly.fromWallClock(local), const DateOnly(2027, 1, 2));
    });
  });
}
