/// Minute-precision helpers (functional spec A10).
///
/// Times the user picks are stored with seconds and milliseconds set to
/// zero. The timer itself stores exact milliseconds, so an existing stored
/// time is never rounded unless the user edits that field.
library;

/// Milliseconds in one minute.
const int kMillisecondsPerMinute = Duration.millisecondsPerMinute;

/// Floors [utcMs] to the start of its UTC minute.
///
/// Works for instants before the epoch too (floor, not truncate toward
/// zero): `-1` ms becomes `-60000` ms.
int floorToMinuteMs(int utcMs) {
  final int remainder = utcMs % kMillisecondsPerMinute;
  if (remainder == 0) return utcMs;
  return utcMs - (remainder < 0 ? remainder + kMillisecondsPerMinute : remainder);
}

/// Returns [value] with seconds and milliseconds set to zero.
///
/// The zone of the result is the same as the input (local or UTC).
DateTime truncateToMinute(DateTime value) =>
    value.copyWith(second: 0, millisecond: 0, microsecond: 0);

/// Combines the calendar date of [date] with [hour] and [minute].
///
/// The result is a local [DateTime] whose seconds and milliseconds are
/// zero. [hour] is 0-23 and [minute] is 0-59.
DateTime combineDateAndTimeToMinute(
  DateTime date, {
  required int hour,
  required int minute,
}) {
  assert(hour >= 0 && hour <= 23, 'hour out of range');
  assert(minute >= 0 && minute <= 59, 'minute out of range');
  return DateTime(date.year, date.month, date.day, hour, minute);
}
