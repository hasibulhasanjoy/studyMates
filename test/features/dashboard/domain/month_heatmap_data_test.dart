@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/features/dashboard/domain/month_heatmap_data.dart';
import 'package:studymates/features/dashboard/domain/stats_calculator.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

import '../../../support/tz_zone_rules.dart';

int minutes(int value) => Duration(minutes: value).inMilliseconds;

MonthHeatmapData build({
  required int year,
  required int month,
  required Map<int, int> totalsByDay,
  required DateTime today,
  int firstWeekday = DateTime.monday,
}) {
  return buildMonthHeatmap(
    month: DateTime(year, month, 1),
    dayTotalsMs: <DateTime, int>{
      for (final MapEntry<int, int> entry in totalsByDay.entries)
        DateTime(year, month, entry.key): entry.value,
    },
    today: today,
    firstWeekday: firstWeekday,
  );
}

HeatmapCell cellOn(MonthHeatmapData data, int day) {
  for (final List<HeatmapCell> week in data.weeks) {
    for (final HeatmapCell cell in week) {
      final DateTime? date = cell.date;
      if (date != null && date.day == day) return cell;
    }
  }
  fail('no cell for day $day');
}

int leadingBlanks(MonthHeatmapData data) {
  return data.weeks.first.takeWhile((HeatmapCell cell) => cell.isBlank).length;
}

List<HeatmapCell> realCells(MonthHeatmapData data) {
  return <HeatmapCell>[
    for (final List<HeatmapCell> week in data.weeks)
      for (final HeatmapCell cell in week)
        if (!cell.isBlank) cell,
  ];
}

void main() {
  late TzZoneRules dhaka;

  setUpAll(() {
    tzdata.initializeTimeZones();
    dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
  });

  int dhakaAt(int year, int month, int day, int hour, int minute) =>
      dhaka.fromWallClock(DateOnly(year, month, day), hour * 60 + minute);

  test('Monday-first leading blanks follow the first weekday of the month', () {
    const List<(int, int, int)> starts = <(int, int, int)>[
      (2026, 6, 0), // Monday
      (2026, 9, 1), // Tuesday
      (2026, 4, 2), // Wednesday
      (2026, 10, 3), // Thursday
      (2026, 5, 4), // Friday
      (2026, 8, 5), // Saturday
      (2026, 2, 6), // Sunday
    ];
    for (final (int year, int month, int expected) in starts) {
      final MonthHeatmapData data = build(
        year: year,
        month: month,
        totalsByDay: const <int, int>{},
        today: DateTime(year, month, 20),
      );
      expect(leadingBlanks(data), expected, reason: 'leading blanks $year-$month');
      expect(data.weeks.first[expected].date, DateTime(year, month, 1));
      expect(data.weekdayOrder, <int>[1, 2, 3, 4, 5, 6, 7]);
    }
  });

  test('Sunday-first and Saturday-first headers start the grid correctly', () {
    final MonthHeatmapData sunday = build(
      year: 2026,
      month: 9,
      totalsByDay: const <int, int>{},
      today: DateTime(2026, 9, 20),
      firstWeekday: DateTime.sunday,
    );
    expect(leadingBlanks(sunday), 2);
    expect(sunday.weekdayOrder, <int>[7, 1, 2, 3, 4, 5, 6]);

    final MonthHeatmapData saturday = build(
      year: 2026,
      month: 9,
      totalsByDay: const <int, int>{},
      today: DateTime(2026, 9, 20),
      firstWeekday: DateTime.saturday,
    );
    expect(leadingBlanks(saturday), 3);
    expect(saturday.weekdayOrder, <int>[6, 7, 1, 2, 3, 4, 5]);
  });

  test('months of 28, 29, 30 and 31 days fill every week to seven cells', () {
    const List<(int, int, int)> months = <(int, int, int)>[
      (2026, 2, 28),
      (2028, 2, 29),
      (2026, 4, 30),
      (2026, 5, 31),
    ];
    for (final (int year, int month, int length) in months) {
      final MonthHeatmapData data = build(
        year: year,
        month: month,
        totalsByDay: const <int, int>{},
        today: DateTime(year, month, 20),
      );
      expect(realCells(data), hasLength(length));
      for (final List<HeatmapCell> week in data.weeks) {
        expect(week, hasLength(7));
        expect(week.any((HeatmapCell cell) => !cell.isBlank), isTrue);
      }
      expect(
        realCells(data).map((HeatmapCell cell) => cell.date?.day).toList(),
        <int>[for (int day = 1; day <= length; day++) day],
      );
    }
  });

  test('the busiest day is level 4 and an empty day is level 0', () {
    final MonthHeatmapData data = build(
      year: 2026,
      month: 11,
      totalsByDay: <int, int>{10: minutes(120), 12: minutes(30)},
      today: DateTime(2026, 11, 20),
    );

    expect(data.hasData, isTrue);
    expect(data.busiestDayMs, minutes(120));
    expect(data.busiestDay, DateTime(2026, 11, 10));
    expect(cellOn(data, 10).level, 4);
    expect(cellOn(data, 10).totalMs, minutes(120));
    expect(cellOn(data, 11).level, 0);
    expect(cellOn(data, 11).totalMs, 0);
  });

  test('integer level boundaries with a 100-minute busiest day', () {
    final MonthHeatmapData data = build(
      year: 2026,
      month: 11,
      totalsByDay: <int, int>{
        1: minutes(100),
        2: minutes(1),
        3: minutes(25),
        4: minutes(26),
        5: minutes(50),
        6: minutes(51),
        7: minutes(75),
        8: minutes(76),
        9: minutes(100),
      },
      today: DateTime(2026, 11, 20),
    );

    expect(cellOn(data, 1).level, 4);
    expect(cellOn(data, 2).level, 1);
    expect(cellOn(data, 3).level, 1);
    expect(cellOn(data, 4).level, 2);
    expect(cellOn(data, 5).level, 2);
    expect(cellOn(data, 6).level, 3);
    expect(cellOn(data, 7).level, 3);
    expect(cellOn(data, 8).level, 4);
    expect(cellOn(data, 9).level, 4);
  });

  test('an all-zero month has no data and never divides by zero', () {
    final MonthHeatmapData empty = build(
      year: 2026,
      month: 11,
      totalsByDay: const <int, int>{},
      today: DateTime(2026, 11, 20),
    );
    expect(empty.hasData, isFalse);
    expect(empty.busiestDayMs, 0);
    expect(empty.busiestDay, isNull);
    for (final HeatmapCell cell in realCells(empty)) {
      expect(cell.level, 0);
      expect(cell.totalMs, 0);
    }

    final MonthHeatmapData zeros = build(
      year: 2026,
      month: 11,
      totalsByDay: <int, int>{for (int day = 1; day <= 30; day++) day: 0},
      today: DateTime(2026, 11, 20),
    );
    expect(zeros.hasData, isFalse);
    expect(zeros.busiestDay, isNull);
  });

  test('a single studied day is level 4 and every other day is 0', () {
    final MonthHeatmapData data = build(
      year: 2026,
      month: 11,
      totalsByDay: <int, int>{20: minutes(45)},
      today: DateTime(2026, 11, 25),
    );
    expect(cellOn(data, 20).level, 4);
    expect(data.busiestDay, DateTime(2026, 11, 20));
    for (final HeatmapCell cell in realCells(data)) {
      if (cell.date?.day == 20) continue;
      expect(cell.level, 0);
    }
  });

  test('a tie keeps the earliest busiest day and both days are level 4', () {
    final MonthHeatmapData data = build(
      year: 2026,
      month: 11,
      totalsByDay: <int, int>{5: minutes(60), 12: minutes(60)},
      today: DateTime(2026, 11, 20),
    );
    expect(cellOn(data, 5).level, 4);
    expect(cellOn(data, 12).level, 4);
    expect(data.busiestDay, DateTime(2026, 11, 5));
  });

  test('today splits past, today and future cells', () {
    final MonthHeatmapData middle = build(
      year: 2026,
      month: 11,
      totalsByDay: const <int, int>{},
      today: DateTime(2026, 11, 15),
    );
    expect(cellOn(middle, 15).isToday, isTrue);
    expect(cellOn(middle, 15).isTappable, isTrue);
    expect(cellOn(middle, 16).isFuture, isTrue);
    expect(cellOn(middle, 16).isTappable, isFalse);
    expect(cellOn(middle, 14).isFuture, isFalse);
    expect(cellOn(middle, 14).isTappable, isTrue);

    final MonthHeatmapData before = build(
      year: 2026,
      month: 11,
      totalsByDay: const <int, int>{},
      today: DateTime(2026, 10, 20),
    );
    for (final HeatmapCell cell in realCells(before)) {
      expect(cell.isFuture, isTrue);
      expect(cell.isToday, isFalse);
      expect(cell.isTappable, isFalse);
    }

    final MonthHeatmapData after = build(
      year: 2026,
      month: 11,
      totalsByDay: const <int, int>{},
      today: DateTime(2026, 12, 2),
    );
    for (final HeatmapCell cell in realCells(after)) {
      expect(cell.isFuture, isFalse);
      expect(cell.isToday, isFalse);
      expect(cell.isTappable, isTrue);
    }
  });

  test('outside entries are ignored and keys with a time part are normalised',
      () {
    final MonthHeatmapData data = buildMonthHeatmap(
      month: DateTime(2026, 11, 18),
      dayTotalsMs: <DateTime, int>{
        DateTime(2026, 11, 10, 14, 30): minutes(90),
        DateTime(2026, 10, 31, 23, 59): minutes(240),
        DateTime(2026, 12, 1): minutes(180),
      },
      today: DateTime(2026, 11, 20),
    );

    expect(data.month, DateTime(2026, 11, 1));
    expect(realCells(data), hasLength(30));
    expect(cellOn(data, 10).totalMs, minutes(90));
    expect(data.busiestDayMs, minutes(90));
    expect(data.busiestDay, DateTime(2026, 11, 10));
    expect(cellOn(data, 10).level, 4);
  });

  test('dates stay consecutive across a DST month', () {
    // March 2026 contains a US/Europe DST change; the grid is built from
    // calendar components, so it must still list exactly 1..31.
    final MonthHeatmapData data = build(
      year: 2026,
      month: 3,
      totalsByDay: <int, int>{8: minutes(30)},
      today: DateTime(2026, 3, 31),
    );
    final List<HeatmapCell> cells = realCells(data);
    expect(cells, hasLength(31));
    for (int i = 0; i < cells.length; i++) {
      final DateTime? date = cells[i].date;
      expect(date, DateTime(2026, 3, i + 1));
      expect(date?.day, i + 1);
    }
    expect(cellOn(data, 8).level, 4);
  });

  test('a 04:00 day start puts an 01:30 session on the previous cell', () {
    const int dayStart = 4 * 60;
    final StatsRangeWindow window = StatsRangeResolver.resolve(
      kind: StatsRangeKind.month,
      selectedDate: const DateOnly(2026, 11, 10),
      dayStartMinutes: dayStart,
      zone: dhaka,
    );

    final StatsSession early = StatsSession(
      id: 'early',
      planId: 'p1',
      planName: 'Plan One',
      planColor: 0xFF5B5BD6,
      subjectId: null,
      subjectName: null,
      subjectColor: null,
      startedAtMs: dhakaAt(2026, 11, 10, 1, 30),
      endedAtMs: dhakaAt(2026, 11, 10, 2, 0),
      note: null,
      source: SessionSource.timer,
      needsReview: false,
      segments: <Segment>[
        Segment(
          id: 'early-1',
          startAt: dhakaAt(2026, 11, 10, 1, 30),
          endAt: dhakaAt(2026, 11, 10, 2, 0),
        ),
      ],
    );

    final StatsSession overnight = StatsSession(
      id: 'late',
      planId: 'p1',
      planName: 'Plan One',
      planColor: 0xFF5B5BD6,
      subjectId: null,
      subjectName: null,
      subjectColor: null,
      startedAtMs: dhakaAt(2026, 11, 9, 23, 0),
      endedAtMs: dhakaAt(2026, 11, 10, 1, 30),
      note: null,
      source: SessionSource.timer,
      needsReview: false,
      segments: <Segment>[
        Segment(
          id: 'late-1',
          startAt: dhakaAt(2026, 11, 9, 23, 0),
          endAt: dhakaAt(2026, 11, 10, 1, 30),
        ),
      ],
    );

    expect(
      StudyDay.studyDayOf(early.startedAtMs, dayStart, dhaka),
      const DateOnly(2026, 11, 9),
    );

    final StatsResult result = StatsCalculator.calculate(
      window: window,
      sessions: <StatsSession>[early, overnight],
      dayStartMinutes: dayStart,
      zone: dhaka,
    );
    final MonthHeatmapData data = buildMonthHeatmap(
      month: DateTime(2026, 11, 1),
      dayTotalsMs: <DateTime, int>{
        for (final DayStats day in result.days)
          DateTime(day.date.year, day.date.month, day.date.day): day.totalMs,
      },
      today: DateTime(2026, 11, 20),
    );

    expect(cellOn(data, 9).totalMs, minutes(180));
    expect(cellOn(data, 9).level, 4);
    expect(cellOn(data, 10).totalMs, 0);
    expect(cellOn(data, 10).level, 0);
    expect(data.busiestDay, DateTime(2026, 11, 9));
  });
}
