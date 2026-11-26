@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/dashboard/domain/week_chart_data.dart';
import 'package:studymates/features/dashboard/presentation/widgets/week_chart_formatters.dart';

WeekChartSegment _segment(String name, int color, int minutes) =>
    WeekChartSegment(
      planId: name,
      planName: name,
      colorArgb: color,
      durationMs: Duration(minutes: minutes).inMilliseconds,
    );

WeekChartDay _day(DateTime date, int minutes, [List<WeekChartSegment>? s]) =>
    WeekChartDay(
      date: date,
      totalMs: Duration(minutes: minutes).inMilliseconds,
      segments: s ?? const <WeekChartSegment>[],
      isSelectedEnd: false,
    );

WeekChartData _data(List<WeekChartDay> days) =>
    WeekChartData(days: days, plans: const <WeekChartPlan>[]);

List<WeekChartDay> _sevenDays({int firstMinutes = 0}) {
  return <WeekChartDay>[
    for (int i = 0; i < 7; i++)
      _day(DateTime(2026, 11, 9 + i), i == 0 ? firstMinutes : 0),
  ];
}

void main() {
  group('weekChartWeekday', () {
    test('formats the three-letter English weekday', () {
      expect(weekChartWeekday(DateTime(2026, 11, 9)), 'Mon');
      expect(weekChartWeekday(DateTime(2026, 11, 10)), 'Tue');
      expect(weekChartWeekday(DateTime(2026, 11, 15)), 'Sun');
    });
  });

  group('weekChartTooltipTitle', () {
    test('formats weekday, day and short month', () {
      expect(weekChartTooltipTitle(DateTime(2026, 11, 10)), 'Tue, 10 Nov');
      expect(weekChartTooltipTitle(DateTime(2027, 1, 2)), 'Sat, 2 Jan');
    });
  });

  group('weekChartTooltipLines', () {
    test('puts the total first, then the day segments in stack order', () {
      final WeekChartDay day = _day(DateTime(2026, 11, 10), 90, <
        WeekChartSegment>[_segment('Plan B', 0xFFF2705E, 60), _segment('Plan A', 0xFF5B5BD6, 30)]);

      final List<WeekChartTooltipLine> lines = weekChartTooltipLines(day);

      expect(lines, hasLength(3));
      expect(lines[0].label, 'Total');
      expect(lines[0].durationText, '1h 30m');
      expect(lines[0].colorArgb, isNull);
      expect(lines[1].label, 'Plan B');
      expect(lines[1].durationText, '1h 0m');
      expect(lines[1].colorArgb, 0xFFF2705E);
      expect(lines[2].label, 'Plan A');
      expect(lines[2].durationText, '30m');
      expect(lines[2].colorArgb, 0xFF5B5BD6);
    });

    test('shows a single No study line for an empty day', () {
      final List<WeekChartTooltipLine> lines = weekChartTooltipLines(
        _day(DateTime(2026, 11, 11), 0),
      );

      expect(
        lines,
        const <WeekChartTooltipLine>[
          WeekChartTooltipLine(label: 'No study', durationText: ''),
        ],
      );
    });
  });

  group('weekChartSemanticsLabel', () {
    test('summarises studied and empty days in order', () {
      final WeekChartData data = _data(<WeekChartDay>[
        _day(DateTime(2026, 11, 9), 90),
        _day(DateTime(2026, 11, 10), 0),
        _day(DateTime(2026, 11, 11), 60),
        _day(DateTime(2026, 11, 12), 0),
        _day(DateTime(2026, 11, 13), 30),
        _day(DateTime(2026, 11, 14), 0),
        _day(DateTime(2026, 11, 15), 0),
      ]);

      expect(
        weekChartSemanticsLabel(data),
        'Study time per day. Mon 1h 30m, Tue no study, Wed 1h 0m, '
        'Thu no study, Fri 30m, Sat no study, Sun no study',
      );
    });

    test('an all-empty week still names every day', () {
      final WeekChartData data = _data(_sevenDays());
      expect(
        weekChartSemanticsLabel(data),
        'Study time per day. Mon no study, Tue no study, Wed no study, '
        'Thu no study, Fri no study, Sat no study, Sun no study',
      );
    });
  });
}
