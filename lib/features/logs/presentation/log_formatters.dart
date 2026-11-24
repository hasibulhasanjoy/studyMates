import 'package:intl/intl.dart';

import '../../../core/domain/time/date_only.dart';
import '../../../core/domain/time/duration_format.dart';
import '../../../core/domain/time/zone_rules.dart';
import '../domain/log_session_item.dart';

/// The plan › subject separator used across the app (UI spec §5.6).
const String kLogBreadcrumbSeparator = '\u203A';

/// The en dash between a row's start and end time.
const String kLogRangeSeparator = '\u2013';

/// The separator between a row's time range and its duration.
const String kLogDetailSeparator = '\u00B7';

/// Stands in for a missing end time (`8:00 AM – …`).
const String kLogOpenEnd = '\u2026';

/// Explicit 12-hour pattern: `h:mm a` (`8:00 AM`, `12:05 AM`).
///
/// Never use `DateFormat.jm()`: it inserts a narrow no-break space in some
/// locales, which breaks the copy in the UI spec.
final DateFormat _timeFormat = DateFormat('h:mm a');

final DateFormat _dayFormat = DateFormat('EEE, d MMM');

final DateFormat _dayWithYearFormat = DateFormat('EEE, d MMM yyyy');

/// `Plan › Subject`, or just the plan when the session has no subject.
String formatRowTitle(LogSessionItem item) {
  final String? subject = item.subjectName;
  if (subject == null || subject.isEmpty) return item.planName;
  return '${item.planName} $kLogBreadcrumbSeparator $subject';
}

/// The row's time range in the device wall clock, e.g. `8:00 AM – 10:15 AM`.
///
/// A null [endMs] (a running or paused session) renders an open range:
/// `8:00 AM – …` (decisions D2 and D4).
String formatTimeRange(int startMs, int? endMs, ZoneRules zone) {
  final String start = _timeFormat.format(zone.toWallClock(startMs));
  if (endMs == null) return '$start $kLogRangeSeparator $kLogOpenEnd';
  final String end = _timeFormat.format(zone.toWallClock(endMs));
  return '$start $kLogRangeSeparator $end';
}

/// The row's second line: time range plus duration, e.g.
/// `8:00 AM – 10:15 AM · 1h 40m`.
///
/// Incomplete rows (running, paused, missing end) show the open range and no
/// duration, because their length is not final yet (decisions D2 and D4).
String formatRowSubtitle(LogSessionItem item, ZoneRules zone) {
  final bool incomplete = item.isIncomplete;
  final String range = formatTimeRange(
    item.session.startedAt,
    incomplete ? null : item.session.endedAt,
    zone,
  );
  if (incomplete) return range;
  return '$range $kLogDetailSeparator ${formatDurationShort(item.activeDuration)}';
}

/// The day header label relative to the current study day (decision D8).
///
/// `Today`, `Yesterday`, otherwise `Tue, 10 Nov`, with the year appended when
/// [studyDay] is in a different year than [todayStudyDay].
String formatDayHeader(DateOnly studyDay, DateOnly todayStudyDay) {
  if (studyDay == todayStudyDay) return 'Today';
  if (studyDay == todayStudyDay.addDays(-1)) return 'Yesterday';
  final DateTime wall = DateTime.utc(
    studyDay.year,
    studyDay.month,
    studyDay.day,
  );
  return studyDay.year == todayStudyDay.year
      ? _dayFormat.format(wall)
      : _dayWithYearFormat.format(wall);
}
