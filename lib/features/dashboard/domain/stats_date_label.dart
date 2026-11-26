import 'package:intl/intl.dart';

import 'package:studymates/core/domain/time/date_only.dart';

import 'stats_range.dart';
import 'stats_range_selection.dart';

/// The en dash used between the two ends of a week label (UI spec A15).
const String kStatsDateEnDash = '\u2013';

/// The date label under the Stats range arrows (assumption A15).
///
/// - Day: `Today`, `Yesterday`, otherwise `Wed, 11 Nov`, adding the year when
///   the day is not in [today]'s year.
/// - Week: `5 Nov – 11 Nov`; both years are shown only when the seven-day
///   window spans two calendar years (`30 Dec 2025 – 5 Jan 2026`).
/// - Month: `November 2026`.
///
/// [today] is the current study day, not the calendar date.
String statsDateLabel(StatsSelection selection, DateOnly today) {
  return switch (selection.kind) {
    StatsRangeKind.day => _dayLabel(selection.selectedDate, today),
    StatsRangeKind.week => _weekLabel(
      selection.rangeStartDate,
      selection.rangeEndDate,
    ),
    StatsRangeKind.month => _monthLabel(selection.selectedDate),
  };
}

String _dayLabel(DateOnly date, DateOnly today) {
  if (date == today) return 'Today';
  if (date == today.addDays(-1)) return 'Yesterday';
  final String pattern = date.year == today.year
      ? 'EEE, d MMM'
      : 'EEE, d MMM yyyy';
  return DateFormat(pattern).format(_toDateTime(date));
}

String _weekLabel(DateOnly start, DateOnly end) {
  if (start.year != end.year) {
    final DateFormat format = DateFormat('d MMM yyyy');
    return '${format.format(_toDateTime(start))} $kStatsDateEnDash '
        '${format.format(_toDateTime(end))}';
  }
  final DateFormat format = DateFormat('d MMM');
  return '${format.format(_toDateTime(start))} $kStatsDateEnDash '
      '${format.format(_toDateTime(end))}';
}

String _monthLabel(DateOnly date) =>
    DateFormat('MMMM yyyy').format(DateTime(date.year, date.month));

DateTime _toDateTime(DateOnly date) =>
    DateTime(date.year, date.month, date.day);
