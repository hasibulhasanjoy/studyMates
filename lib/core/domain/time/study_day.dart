import 'date_only.dart';
import 'zone_rules.dart';

/// Study-day attribution (functional spec §11).
///
/// A study day is the local calendar day whose clock starts at
/// `dayStartMinutes` after midnight; a session counts wholly toward the
/// study day in which its first segment started. Grouping is computed at
/// read time, never stored.
abstract final class StudyDay {
  /// The study day owning the instant [startedAtMs].
  ///
  /// Converts to the zone's wall clock, subtracts [dayStartMinutes] from the
  /// fields, and takes the calendar date. Because [ZoneRules.toWallClock]
  /// carries the fields in a UTC `DateTime`, plain [Duration] subtraction is
  /// safe even across daylight-saving changes.
  static DateOnly studyDayOf(
    int startedAtMs,
    int dayStartMinutes,
    ZoneRules zone,
  ) {
    assert(
      dayStartMinutes >= 0 && dayStartMinutes <= 1439,
      'dayStartMinutes out of range',
    );
    final DateTime wall = zone.toWallClock(startedAtMs);
    final DateTime shifted = wall.subtract(Duration(minutes: dayStartMinutes));
    return DateOnly.fromWallClock(shifted);
  }

  /// The half-open instant range `[start, end)` (UTC epoch milliseconds) of
  /// the study day beginning at local [date] + [dayStartMinutes].
  ///
  /// Both ends are built from local date and time components (never
  /// "start + 24h"), so a daylight-saving day yields 23 or 25 hours.
  /// Consecutive days stay contiguous: `range(d).end == range(d + 1).start`.
  static ({int start, int end}) studyDayRange(
    DateOnly date,
    int dayStartMinutes,
    ZoneRules zone,
  ) {
    assert(
      dayStartMinutes >= 0 && dayStartMinutes <= 1439,
      'dayStartMinutes out of range',
    );
    final int start = zone.fromWallClock(date, dayStartMinutes);
    final int end = zone.fromWallClock(date.addDays(1), dayStartMinutes);
    return (start: start, end: end);
  }
}
