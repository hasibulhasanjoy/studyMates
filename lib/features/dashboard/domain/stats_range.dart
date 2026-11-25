import 'package:studymates/core/domain/time/calendar_month.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';

/// The dashboard range selector (functional spec FR-DSH-1).
///
/// Only Day, Week and Month exist in the MVP; there is no Custom range.
enum StatsRangeKind { day, week, month }

/// One resolved dashboard range: the study days it covers and the exact
/// half-open instant window `[startMs, endMs)` to query.
///
/// [days] lists one entry per study day, inclusive and in date order, and is
/// unmodifiable. Value equality compares every field, so a provider can use
/// the window itself as a cache key.
final class StatsRangeWindow {
  /// Creates a window; [days] is copied into an unmodifiable list.
  StatsRangeWindow({
    required this.kind,
    required this.selectedDate,
    required this.firstDay,
    required this.lastDay,
    required this.startMs,
    required this.endMs,
    required List<DateOnly> days,
  }) : days = List<DateOnly>.unmodifiable(days),
       assert(days.isNotEmpty, 'a window has at least one study day'),
       assert(days.first == firstDay, 'days must start at firstDay'),
       assert(days.last == lastDay, 'days must end at lastDay');

  /// Which range the user picked.
  final StatsRangeKind kind;

  /// The day the user was looking at; for Week it is the last day.
  final DateOnly selectedDate;

  /// First study day of the window (inclusive).
  final DateOnly firstDay;

  /// Last study day of the window (inclusive).
  final DateOnly lastDay;

  /// UTC epoch milliseconds, inclusive.
  final int startMs;

  /// UTC epoch milliseconds, exclusive.
  final int endMs;

  /// Every study day in the window, in date order. Unmodifiable.
  final List<DateOnly> days;

  /// Number of study days in the window (1, 7 or the month length).
  int get dayCount => days.length;

  @override
  bool operator ==(Object other) {
    if (other is! StatsRangeWindow) return false;
    if (identical(this, other)) return true;
    if (kind != other.kind ||
        selectedDate != other.selectedDate ||
        firstDay != other.firstDay ||
        lastDay != other.lastDay ||
        startMs != other.startMs ||
        endMs != other.endMs ||
        days.length != other.days.length) {
      return false;
    }
    for (int i = 0; i < days.length; i++) {
      if (days[i] != other.days[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    kind,
    selectedDate,
    firstDay,
    lastDay,
    startMs,
    endMs,
    Object.hashAll(days),
  );

  @override
  String toString() =>
      'StatsRangeWindow(${kind.name}, $selectedDate, $firstDay..$lastDay, '
      '$startMs..$endMs, ${days.length} days)';
}

/// Turns a range kind plus a selected date into a [StatsRangeWindow]
/// (functional spec §11, §12 step 1).
///
/// The instant window always comes from [StudyDay.studyDayRange] on the first
/// and last day, so a daylight-saving day contributes its true elapsed time
/// (23 or 25 hours) instead of a fixed 24 hours.
abstract final class StatsRangeResolver {
  /// Resolves [kind] around [selectedDate] for the given [dayStartMinutes].
  ///
  /// - Day: the selected study day.
  /// - Week: 7 study days ending on [selectedDate] (first = selected - 6).
  /// - Month: the calendar month containing [selectedDate].
  static StatsRangeWindow resolve({
    required StatsRangeKind kind,
    required DateOnly selectedDate,
    required int dayStartMinutes,
    required ZoneRules zone,
  }) {
    final (DateOnly firstDay, DateOnly lastDay) = switch (kind) {
      StatsRangeKind.day => (selectedDate, selectedDate),
      StatsRangeKind.week => (selectedDate.addDays(-6), selectedDate),
      StatsRangeKind.month => (
        CalendarMonth.firstOfMonth(selectedDate),
        CalendarMonth.lastOfMonth(selectedDate),
      ),
    };

    final List<DateOnly> days = <DateOnly>[];
    for (
      DateOnly day = firstDay;
      day <= lastDay;
      day = day.addDays(1)
    ) {
      days.add(day);
    }

    final ({int start, int end}) firstRange = StudyDay.studyDayRange(
      firstDay,
      dayStartMinutes,
      zone,
    );
    final ({int start, int end}) lastRange = StudyDay.studyDayRange(
      lastDay,
      dayStartMinutes,
      zone,
    );

    return StatsRangeWindow(
      kind: kind,
      selectedDate: selectedDate,
      firstDay: firstDay,
      lastDay: lastDay,
      startMs: firstRange.start,
      endMs: lastRange.end,
      days: days,
    );
  }

  /// The selected date moved by [steps] ranges (negative = previous).
  ///
  /// Day moves ±1 day, Week ±7 days, Month ±1 month. Month arithmetic clamps
  /// the day to the target month's length (31 Jan -> 28 Feb 2026).
  static DateOnly shift(
    StatsRangeKind kind,
    DateOnly selectedDate,
    int steps,
  ) {
    return switch (kind) {
      StatsRangeKind.day => selectedDate.addDays(steps),
      StatsRangeKind.week => selectedDate.addDays(steps * 7),
      StatsRangeKind.month => CalendarMonth.addMonthsClamped(
        selectedDate,
        steps,
      ),
    };
  }
}
