import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/stats_date_label.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_range_selection.dart';

const DateOnly today = DateOnly(2026, 11, 26);

StatsSelection day(int y, int m, int d) =>
    StatsSelection(kind: StatsRangeKind.day, selectedDate: DateOnly(y, m, d));

StatsSelection week(int y, int m, int d) =>
    StatsSelection(kind: StatsRangeKind.week, selectedDate: DateOnly(y, m, d));

StatsSelection month(int y, int m, int d) =>
    StatsSelection(kind: StatsRangeKind.month, selectedDate: DateOnly(y, m, d));

void main() {
  group('Day label', () {
    test('today and yesterday use words', () {
      expect(statsDateLabel(day(2026, 11, 26), today), 'Today');
      expect(statsDateLabel(day(2026, 11, 25), today), 'Yesterday');
    });

    test('an older day in the same year has no year', () {
      expect(statsDateLabel(day(2026, 11, 11), today), 'Wed, 11 Nov');
    });

    test('a day in another year adds the year', () {
      expect(statsDateLabel(day(2025, 11, 11), today), 'Tue, 11 Nov 2025');
    });

    test('yesterday across New Year still says Yesterday', () {
      expect(
        statsDateLabel(day(2025, 12, 31), const DateOnly(2026, 1, 1)),
        'Yesterday',
      );
    });
  });

  group('Week label', () {
    test('a week in one year has no years', () {
      expect(statsDateLabel(week(2026, 11, 11), today), '5 Nov \u2013 11 Nov');
    });

    test('a week ending today still shows both dates', () {
      expect(statsDateLabel(week(2026, 11, 26), today), '20 Nov \u2013 26 Nov');
    });

    test('a week spanning two years shows both years', () {
      expect(
        statsDateLabel(week(2026, 1, 5), today),
        '30 Dec 2025 \u2013 5 Jan 2026',
      );
    });

    test('a week entirely in another year has no years', () {
      expect(statsDateLabel(week(2025, 11, 12), today), '6 Nov \u2013 12 Nov');
    });
  });

  test('Month label is the full month name and year', () {
    expect(statsDateLabel(month(2026, 11, 11), today), 'November 2026');
  });
}
