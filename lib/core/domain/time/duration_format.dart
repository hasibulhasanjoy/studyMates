library;

/// Duration formatters for the UI (functional spec §8.2, UI spec §5).
///
/// Both formatters format the whole [Duration]; never sum pre-rounded parts.
/// Negative inputs are clamped to zero.

/// `2h 30m`, `40m`, `0m`, `1h 0m`.
///
/// Truncates (floors) to whole minutes; zero hours gives `Nm`, otherwise
/// `Xh Ym` with unpadded minutes (an exact hour shows `1h 0m`).
String formatDurationShort(Duration d) {
  final int totalMinutes = d.inMinutes < 0 ? 0 : d.inMinutes;
  final int hours = totalMinutes ~/ 60;
  final int minutes = totalMinutes % 60;
  if (hours == 0) return '${minutes}m';
  return '${hours}h ${minutes}m';
}

/// `01:24:05` — zero-padded `HH:MM:SS`; hours may exceed two digits
/// (`100:00:00`). Negative inputs are clamped to zero.
String formatDurationClock(Duration d) {
  final int totalSeconds = d.inSeconds < 0 ? 0 : d.inSeconds;
  final int hours = totalSeconds ~/ 3600;
  final int minutes = (totalSeconds % 3600) ~/ 60;
  final int seconds = totalSeconds % 60;
  final String hh = hours.toString().padLeft(2, '0');
  final String mm = minutes.toString().padLeft(2, '0');
  final String ss = seconds.toString().padLeft(2, '0');
  return '$hh:$mm:$ss';
}
