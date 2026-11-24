import 'package:intl/intl.dart';

import '../../../core/domain/time/date_only.dart';
import '../../../core/domain/time/duration_format.dart';
import '../../../core/domain/time/zone_rules.dart';

/// The arrow between a segment's start and end (UI spec §5.7).
const String kSegmentArrow = '\u2192';

/// The separator before a segment's duration, e.g. `(40m)`.
const String kSegmentDurationOpen = '(';

/// The separator after a segment's duration.
const String kSegmentDurationClose = ')';

/// The separator between the segment count and the session range (D15).
const String kSegmentsSummarySeparator = '\u00B7';

/// The en dash between the first start and last end in the summary.
const String kSegmentsSummaryDash = '\u2013';

final DateFormat _timeFormat = DateFormat('H:mm');

final DateFormat _dateFormat = DateFormat('EEE d MMM');

/// `8:00 → 8:40 (40m)`, with a `Tue 10 Nov ` prefix when the segment's
/// calendar date differs from [firstDate] (decision D14).
String formatSegmentRow({
  required int startMs,
  required int endMs,
  required ZoneRules zone,
  required DateTime firstDate,
}) {
  final DateTime start = zone.toWallClock(startMs);
  final DateTime end = zone.toWallClock(endMs);
  final String prefix = _sameDate(start, firstDate)
      ? ''
      : '${_dateFormat.format(start)} ';
  return '$prefix${_timeFormat.format(start)} $kSegmentArrow '
      '${_timeFormat.format(end)} '
      '${formatSegmentDuration(endMs - startMs)}';
}

/// `(40m)`; a zero or negative length renders `(0m)`.
String formatSegmentDuration(int durationMs) {
  final Duration duration = Duration(
    milliseconds: durationMs > 0 ? durationMs : 0,
  );
  return '$kSegmentDurationOpen${formatDurationShort(duration)}'
      '$kSegmentDurationClose';
}

/// `3 segments \u00B7 8:00 \u2013 10:15` (decision D15).
String formatSegmentsSummary({
  required int count,
  required int startMs,
  required int endMs,
  required ZoneRules zone,
}) {
  final String label = count == 1 ? '1 segment' : '$count segments';
  final String start = _timeFormat.format(zone.toWallClock(startMs));
  final String end = _timeFormat.format(zone.toWallClock(endMs));
  return '$label $kSegmentsSummarySeparator $start $kSegmentsSummaryDash $end';
}

/// A date field value: `Tue 10 Nov`.
String formatFieldDate(DateOnly date) =>
    _dateFormat.format(DateTime.utc(date.year, date.month, date.day));

/// A time field value: `8:00`, `0:05`, `23:59` (24-hour, no leading zero).
String formatFieldTime(int minuteOfDay) {
  final int hour = minuteOfDay ~/ 60;
  final int minute = minuteOfDay % 60;
  return '$hour:${minute.toString().padLeft(2, '0')}';
}

/// The header's derived study date, e.g. `Tue 10 Nov`.
String formatStudyDate(DateTime wallClock) => _dateFormat.format(wallClock);

/// The inline note shown when the first start moves study day (D13).
String formatStudyDayShift(DateTime newStudyDay) =>
    'Moves to ${_dateFormat.format(newStudyDay)}';

bool _sameDate(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
