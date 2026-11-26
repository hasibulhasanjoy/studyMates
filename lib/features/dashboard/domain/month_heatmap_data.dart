/// Month view heatmap model (ticket T-30, functional spec FR-DSH-6).
///
/// Turns "the totals per study day of one month" into a ready-to-draw grid.
/// All calendar and intensity math lives here; the widget only paints.
/// Pure Dart: no Flutter imports, no clock, no I/O.
library;

bool _cellListEquals(List<HeatmapCell> a, List<HeatmapCell> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _weekListEquals(List<List<HeatmapCell>> a, List<List<HeatmapCell>> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (!_cellListEquals(a[i], b[i])) return false;
  }
  return true;
}

/// One square of the month grid.
///
/// [date] is null for a leading or trailing blank that pads a week to seven
/// columns. [level] is the discrete intensity 0 (no study) to 4 (busiest day).
final class HeatmapCell {
  /// Creates a real cell, or a padded one when [date] is null.
  const HeatmapCell({
    required this.date,
    required this.totalMs,
    required this.level,
    required this.isToday,
    required this.isFuture,
  });

  /// A leading/trailing blank: no date, no time, level 0.
  const HeatmapCell.blank()
    : date = null,
      totalMs = 0,
      level = 0,
      isToday = false,
      isFuture = false;

  /// Date-only local `DateTime`, or null for a blank cell.
  final DateTime? date;

  /// Studied milliseconds attributed to the day; 0 for blanks and empty days.
  final int totalMs;

  /// Intensity 0..4; 4 is the busiest day of the month.
  final int level;

  /// True when the cell is the current study day.
  final bool isToday;

  /// True when the cell is after the current study day.
  final bool isFuture;

  /// True for a leading/trailing padding cell.
  bool get isBlank => date == null;

  /// True when the cell is a real day that is not in the future.
  bool get isTappable => date != null && !isFuture;

  @override
  bool operator ==(Object other) =>
      other is HeatmapCell &&
      date == other.date &&
      totalMs == other.totalMs &&
      level == other.level &&
      isToday == other.isToday &&
      isFuture == other.isFuture;

  @override
  int get hashCode => Object.hash(date, totalMs, level, isToday, isFuture);

  @override
  String toString() =>
      'HeatmapCell(${date ?? 'blank'}, total: $totalMs, level: $level, '
      'today: $isToday, future: $isFuture)';
}

/// A whole month laid out as calendar weeks, ready for [MonthHeatmap].
///
/// Every week has exactly seven cells; [weeks] is unmodifiable and never
/// contains an all-blank week. Value equality compares every field.
final class MonthHeatmapData {
  /// Creates the grid; [weeks] and [weekdayOrder] are copied into
  /// unmodifiable lists.
  MonthHeatmapData({
    required this.month,
    required List<List<HeatmapCell>> weeks,
    required this.busiestDayMs,
    required this.busiestDay,
    required List<int> weekdayOrder,
  }) : weeks = List<List<HeatmapCell>>.unmodifiable(
         <List<HeatmapCell>>[
           for (final List<HeatmapCell> week in weeks)
             List<HeatmapCell>.unmodifiable(week),
         ],
       ),
       weekdayOrder = List<int>.unmodifiable(weekdayOrder),
       assert(weeks.isNotEmpty, 'a month has at least one week'),
       assert(busiestDayMs >= 0, 'a month total is never negative');

  /// First day of the month, date-only local `DateTime`.
  final DateTime month;

  /// Calendar weeks, each with exactly seven cells, in row-major order.
  final List<List<HeatmapCell>> weeks;

  /// Largest day total of the month in milliseconds; 0 for an empty month.
  final int busiestDayMs;

  /// The busiest day (earliest date on a tie), or null for an empty month.
  final DateTime? busiestDay;

  /// ISO weekday numbers in header order, for example Monday-first
  /// `[1, 2, 3, 4, 5, 6, 7]`.
  final List<int> weekdayOrder;

  /// True when at least one day of the month has studied time.
  bool get hasData => busiestDayMs > 0;

  @override
  bool operator ==(Object other) =>
      other is MonthHeatmapData &&
      month == other.month &&
      busiestDayMs == other.busiestDayMs &&
      busiestDay == other.busiestDay &&
      _weekListEquals(weeks, other.weeks) &&
      _intListEquals(weekdayOrder, other.weekdayOrder);

  @override
  int get hashCode => Object.hash(
    month,
    busiestDayMs,
    busiestDay,
    Object.hashAll(<int>[for (final List<HeatmapCell> week in weeks) Object.hashAll(week)]),
    Object.hashAll(weekdayOrder),
  );

  @override
  String toString() =>
      'MonthHeatmapData(${month.year}-${month.month}, weeks: ${weeks.length}, '
      'busiest: $busiestDayMs ms)';
}

bool _intListEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Builds the calendar grid for the month containing [month] (ticket T-30).
///
/// [dayTotalsMs] holds the per-study-day totals already produced by the
/// dashboard calculator, keyed by date (a time part is ignored). Days missing
/// from the map are empty. Entries outside the month are ignored.
///
/// [today] is the current study day (not the calendar day); days after it are
/// not tappable. [firstWeekday] is an ISO weekday number and defaults to
/// [DateTime.monday].
///
/// Intensity is relative to the busiest day of the month:
/// `level = ((totalMs * 4 + busiestMs - 1) ~/ busiestMs)` clamped to 1..4 for
/// a positive total, so the busiest day is always level 4 and every empty day
/// is level 0. An empty month never divides by zero.
MonthHeatmapData buildMonthHeatmap({
  required DateTime month,
  required Map<DateTime, int> dayTotalsMs,
  required DateTime today,
  int firstWeekday = DateTime.monday,
}) {
  assert(
    firstWeekday >= DateTime.monday && firstWeekday <= DateTime.sunday,
    'firstWeekday must be an ISO weekday number 1..7',
  );

  final int year = month.year;
  final int monthNumber = month.month;
  final int daysInMonth = DateTime.utc(year, monthNumber + 1, 0).day;

  // Normalise every caller key to a date-only (year, month, day) number so a
  // key with a time part still lands on the right cell.
  final Map<int, int> totalsByDay = <int, int>{};
  for (final MapEntry<DateTime, int> entry in dayTotalsMs.entries) {
    final DateTime key = entry.key;
    final int ms = entry.value < 0 ? 0 : entry.value;
    final int dayKey = _dayKey(key.year, key.month, key.day);
    totalsByDay[dayKey] = (totalsByDay[dayKey] ?? 0) + ms;
  }

  int busiestMs = 0;
  DateTime? busiestDay;
  for (int day = 1; day <= daysInMonth; day++) {
    final int totalMs = totalsByDay[_dayKey(year, monthNumber, day)] ?? 0;
    // Strict `>` keeps the earliest date on a tie.
    if (totalMs > busiestMs) {
      busiestMs = totalMs;
      busiestDay = DateTime(year, monthNumber, day);
    }
  }

  final int leadingBlanks =
      (_weekdayOf(year, monthNumber, 1) - firstWeekday + 7) % 7;
  final List<List<HeatmapCell>> weeks = <List<HeatmapCell>>[];
  List<HeatmapCell> currentWeek = <HeatmapCell>[
    for (int i = 0; i < leadingBlanks; i++) const HeatmapCell.blank(),
  ];

  for (int day = 1; day <= daysInMonth; day++) {
    final DateTime date = DateTime(year, monthNumber, day);
    final int totalMs = totalsByDay[_dayKey(year, monthNumber, day)] ?? 0;
    currentWeek.add(
      HeatmapCell(
        date: date,
        totalMs: totalMs,
        level: _levelFor(totalMs, busiestMs),
        isToday: _isSameDay(date, today),
        isFuture: _isAfter(date, today),
      ),
    );
    if (currentWeek.length == 7) {
      weeks.add(currentWeek);
      currentWeek = <HeatmapCell>[];
    }
  }

  if (currentWeek.isNotEmpty) {
    while (currentWeek.length < 7) {
      currentWeek.add(const HeatmapCell.blank());
    }
    weeks.add(currentWeek);
  }

  return MonthHeatmapData(
    month: DateTime(year, monthNumber, 1),
    weeks: weeks,
    busiestDayMs: busiestMs,
    busiestDay: busiestDay,
    weekdayOrder: <int>[
      for (int i = 0; i < 7; i++) (firstWeekday - 1 + i) % 7 + 1,
    ],
  );
}

int _dayKey(int year, int month, int day) => (year * 10000) + (month * 100) + day;

int _weekdayOf(int year, int month, int day) =>
    DateTime.utc(year, month, day).weekday;

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool _isAfter(DateTime date, DateTime today) {
  if (date.year != today.year) return date.year > today.year;
  if (date.month != today.month) return date.month > today.month;
  return date.day > today.day;
}

int _levelFor(int totalMs, int busiestMs) {
  if (totalMs <= 0 || busiestMs <= 0) return 0;
  final int scaled = (totalMs * 4 + busiestMs - 1) ~/ busiestMs;
  if (scaled < 1) return 1;
  if (scaled > 4) return 4;
  return scaled;
}
