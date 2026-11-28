/// Preset values and formatting helpers for the Settings screen (T-34).
///
/// Pure Dart: no Flutter imports, so the domain-purity test keeps passing.
/// The screens decide which preset list belongs to which setting; this file
/// owns the values, the display copy and the "keep an out-of-list stored
/// value visible" rule.
library;

import 'app_theme_mode.dart';

/// Preset values for the unfinished-session threshold, in hours.
const List<int> kUnfinishedThresholdHourPresets = <int>[
  1,
  2,
  4,
  6,
  8,
  12,
  16,
  24,
];

/// Preset values for auto-stop, in hours; 0 means off.
const List<int> kAutoStopHourPresets = <int>[0, 4, 6, 8, 12, 16, 24];

/// Preset values for the minimum kept session length, in seconds; 0 is off.
const List<int> kMinSessionSecondPresets = <int>[0, 30, 60, 120, 300, 600];

/// Formats [minutes] after midnight as a 12-hour wall-clock time.
///
/// `0 -> 12:00 AM`, `270 -> 4:30 AM`, `720 -> 12:00 PM`, `1439 -> 11:59 PM`.
String formatMinutesOfDay(int minutes) {
  assert(minutes >= 0 && minutes <= 1439, 'minutes out of range');
  final int hour24 = minutes ~/ 60;
  final int minute = minutes % 60;
  final String period = hour24 < 12 ? 'AM' : 'PM';
  final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return '$hour12:${minute.toString().padLeft(2, '0')} $period';
}

/// Turns a wall-clock hour (0-23) and minute (0-59) into minutes after
/// midnight (0-1439).
int minutesFromHourMinute(int hour, int minute) {
  assert(hour >= 0 && hour <= 23, 'hour out of range');
  assert(minute >= 0 && minute <= 59, 'minute out of range');
  return hour * 60 + minute;
}

/// Formats a count of hours for a settings row; 0 is `Off`.
String formatHours(int hours) {
  if (hours <= 0) return 'Off';
  return hours == 1 ? '1 hour' : '$hours hours';
}

/// Formats a count of seconds for a settings row; 0 is `Off`.
String formatSeconds(int seconds) {
  if (seconds <= 0) return 'Off';
  if (seconds < 60) return seconds == 1 ? '1 second' : '$seconds seconds';
  if (seconds % 60 != 0) return '$seconds seconds';
  final int minutes = seconds ~/ 60;
  return minutes == 1 ? '1 minute' : '$minutes minutes';
}

/// Formats a boolean preference the way the Settings rows label it.
String formatOnOff(bool value) => value ? 'On' : 'Off';

/// Formats a theme mode the way the Settings theme picker labels it.
String formatThemeMode(AppThemeMode mode) {
  return switch (mode) {
    AppThemeMode.system => 'System',
    AppThemeMode.light => 'Light',
    AppThemeMode.dark => 'Dark',
  };
}

/// Formats a count of seconds without folding whole minutes into minutes.
///
/// The restore-defaults list must read `60 seconds`, while the Settings row
/// itself uses [formatSeconds] and reads `1 minute`.
String formatSecondsExact(int seconds) {
  if (seconds <= 0) return 'Off';
  return seconds == 1 ? '1 second' : '$seconds seconds';
}

/// The values a choice dialog shows: every preset plus [current] when it is
/// not a preset, sorted ascending and without duplicates.
///
/// Keeping the stored value in the list means a value written outside the UI
/// (for example by an older build) is still shown and marked as selected.
List<int> buildOptionList(List<int> presets, int current) {
  final Set<int> values = <int>{...presets, current};
  final List<int> sorted = values.toList()..sort();
  return List<int>.unmodifiable(sorted);
}
