import 'date_only.dart';

/// Calendar-month helpers for [DateOnly] (ticket T-27).
///
/// Additive only: [DateOnly] keeps its existing behaviour. These helpers exist
/// because the dashboard Month range needs the first and last day of a month
/// and month arithmetic that clamps the day to the target month's length
/// (31 Jan + 1 month = 28 Feb).
abstract final class CalendarMonth {
  /// True when [year] is a Gregorian leap year.
  static bool isLeapYear(int year) =>
      (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

  /// Number of days in [month] (1-12) of [year]: 28, 29, 30 or 31.
  static int daysInMonth(int year, int month) {
    assert(month >= 1 && month <= 12, 'month out of range');
    return switch (month) {
      2 => isLeapYear(year) ? 29 : 28,
      4 || 6 || 9 || 11 => 30,
      _ => 31,
    };
  }

  /// The first day of the month containing [date].
  static DateOnly firstOfMonth(DateOnly date) =>
      DateOnly(date.year, date.month, 1);

  /// The last day of the month containing [date].
  static DateOnly lastOfMonth(DateOnly date) =>
      DateOnly(date.year, date.month, daysInMonth(date.year, date.month));

  /// [date] moved by [months] (negative for earlier), keeping its day of the
  /// month when the target month is long enough and clamping to the target
  /// month's last day otherwise (31 Jan + 1 month -> 28 Feb; 29 Feb 2028 +
  /// 12 months -> 28 Feb 2029).
  static DateOnly addMonthsClamped(DateOnly date, int months) {
    final int totalMonths = date.year * 12 + (date.month - 1) + months;
    final int year = totalMonths ~/ 12;
    final int month = totalMonths % 12 + 1;
    assert(year >= 1, 'resulting year out of range');
    final int lastDay = daysInMonth(year, month);
    final int day = date.day <= lastDay ? date.day : lastDay;
    return DateOnly(year, month, day);
  }
}
