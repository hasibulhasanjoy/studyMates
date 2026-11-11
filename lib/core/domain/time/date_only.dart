import 'zone_rules.dart';

/// A calendar date without time-of-day or zone, identified by
/// `(year, month, day)` (spec §11).
///
/// Value class: comparable, immutable, no zone of its own. Convert between
/// [DateOnly] and instants through a [ZoneRules].
final class DateOnly implements Comparable<DateOnly> {
  const DateOnly(this.year, this.month, this.day)
      : assert(year >= 1),
        assert(month >= 1 && month <= 12),
        assert(day >= 1 && day <= 31);

  /// The date part of a wall-clock [DateTime] (any `isUtc`; only the
  /// calendar fields are read).
  factory DateOnly.fromWallClock(DateTime wallClock) => DateOnly(
        wallClock.year,
        wallClock.month,
        wallClock.day,
      );

  final int year;
  final int month;
  final int day;

  /// ISO weekday: 1 = Monday ... 7 = Sunday.
  int get weekday => DateTime.utc(year, month, day).weekday;

  /// A date [days] later (negative for earlier), computed in UTC so the
  /// result is immune to daylight-saving changes.
  DateOnly addDays(int days) {
    final shifted = DateTime.utc(year, month, day).add(Duration(days: days));
    return DateOnly(shifted.year, shifted.month, shifted.day);
  }

  @override
  int compareTo(DateOnly other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  bool operator <(DateOnly other) => compareTo(other) < 0;
  bool operator >(DateOnly other) => compareTo(other) > 0;
  bool operator <=(DateOnly other) => compareTo(other) <= 0;
  bool operator >=(DateOnly other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is DateOnly &&
      year == other.year &&
      month == other.month &&
      day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  /// ISO form `yyyy-MM-dd`, zero-padded.
  @override
  String toString() {
    final mm = month.toString().padLeft(2, '0');
    final dd = day.toString().padLeft(2, '0');
    return '$year-$mm-$dd';
  }
}
