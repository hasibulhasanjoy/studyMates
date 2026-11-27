import 'package:studymates/core/domain/time/calendar_month.dart';
import 'package:studymates/core/domain/time/date_only.dart';

import 'stats_range.dart';

/// The user's dashboard selection: a range mode plus the selected study day
/// (ticket T-28, assumptions A1-A7).
///
/// [selectedDate] is a date-only study day, never an instant. For
/// [StatsRangeKind.week] it is the LAST day of the seven-day window; for
/// [StatsRangeKind.month] it is any day inside the selected month.
///
/// Navigation is pure and zone-free: every shift uses calendar arithmetic on
/// [DateOnly], so a daylight-saving day cannot move the selection to another
/// date. The selected date never moves into the future ([canGoNext] and
/// [clampedTo]).
final class StatsSelection {
  /// Creates a selection; [selectedDate] is clamped by the caller.
  const StatsSelection({required this.kind, required this.selectedDate});

  /// Which range the user picked.
  final StatsRangeKind kind;

  /// The study day the user was looking at; for Week it is the last day.
  final DateOnly selectedDate;

  /// Alias for [kind], matching the Stats screen vocabulary.
  StatsRangeKind get mode => kind;

  /// Alias for [selectedDate], matching the Stats screen vocabulary.
  DateOnly get date => selectedDate;

  /// First study day of the visible range (inclusive).
  DateOnly get rangeStartDate => switch (kind) {
    StatsRangeKind.day => selectedDate,
    StatsRangeKind.week => selectedDate.addDays(-6),
    StatsRangeKind.month => CalendarMonth.firstOfMonth(selectedDate),
  };

  /// Last study day of the visible range (inclusive).
  DateOnly get rangeEndDate => switch (kind) {
    StatsRangeKind.day || StatsRangeKind.week => selectedDate,
    StatsRangeKind.month => CalendarMonth.lastOfMonth(selectedDate),
  };

  /// Whether [date] falls inside the visible range, both bounds included.
  bool containsDate(DateOnly date) =>
      date >= rangeStartDate && date <= rangeEndDate;

  /// The same selection with another mode, keeping the selected date (A6).
  StatsSelection withMode(StatsRangeKind mode) =>
      StatsSelection(kind: mode, selectedDate: selectedDate);

  /// The selection moved by [direction] ranges (negative = previous):
  /// Day moves one study day, Week seven, Month one calendar month with
  /// safe day-of-month clamping (A3, A5, A7).
  StatsSelection shifted(int direction) => StatsSelection(
    kind: kind,
    selectedDate: StatsRangeResolver.shift(kind, selectedDate, direction),
  );

  /// False when the visible range already reaches [today] (A4).
  ///
  /// Future ranges are also disabled: the dashboard never shows a range that
  /// starts after today.
  bool canGoNext(DateOnly today) => today > rangeEndDate;

  /// The same selection with [selectedDate] pulled back to [today] when it
  /// lies in the future (A5); otherwise returns this instance unchanged.
  StatsSelection clampedTo(DateOnly today) => selectedDate > today
      ? StatsSelection(kind: kind, selectedDate: today)
      : this;

  @override
  bool operator ==(Object other) =>
      other is StatsSelection &&
      kind == other.kind &&
      selectedDate == other.selectedDate;

  @override
  int get hashCode => Object.hash(kind, selectedDate);

  @override
  String toString() => 'StatsSelection(${kind.name}, $selectedDate)';
}
