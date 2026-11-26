import 'package:intl/intl.dart';

import 'package:studymates/core/domain/time/duration_format.dart';

import '../../domain/week_chart_data.dart';

/// Label for the first tooltip/semantics line of a studied day.
const String kWeekChartTotalLabel = 'Total';

/// Copy used instead of a duration for a day with no study.
const String kWeekChartNoStudyLabel = 'No study';

/// Three-letter weekday for a chart X-axis tick, for example `Mon`.
String weekChartWeekday(DateTime date) => DateFormat('EEE').format(date);

/// Tooltip heading for a day, for example `Tue, 10 Nov`.
String weekChartTooltipTitle(DateTime date) =>
    DateFormat('EEE, d MMM').format(date);

/// One line inside a day's tooltip.
final class WeekChartTooltipLine {
  /// Creates a tooltip line.
  const WeekChartTooltipLine({
    required this.label,
    required this.durationText,
    this.colorArgb,
  });

  /// Plan name, `Total`, or `No study`.
  final String label;

  /// Compact duration such as `1h 30m`; empty for `No study`.
  final String durationText;

  /// ARGB plan colour for a plan line; null for the total and empty lines.
  final int? colorArgb;

  @override
  bool operator ==(Object other) =>
      other is WeekChartTooltipLine &&
      label == other.label &&
      durationText == other.durationText &&
      colorArgb == other.colorArgb;

  @override
  int get hashCode => Object.hash(label, durationText, colorArgb);

  @override
  String toString() =>
      'WeekChartTooltipLine($label, "$durationText", #$colorArgb)';
}

/// Tooltip content for one bar: total first, then that day's plan slices.
///
/// A day with no study returns a single `No study` line with no duration.
List<WeekChartTooltipLine> weekChartTooltipLines(WeekChartDay day) {
  if (day.totalMs <= 0) {
    return const <WeekChartTooltipLine>[
      WeekChartTooltipLine(
        label: kWeekChartNoStudyLabel,
        durationText: '',
      ),
    ];
  }

  return <WeekChartTooltipLine>[
    WeekChartTooltipLine(
      label: kWeekChartTotalLabel,
      durationText: _duration(day.totalMs),
    ),
    for (final WeekChartSegment segment in day.segments)
      WeekChartTooltipLine(
        label: segment.planName,
        durationText: _duration(segment.durationMs),
        colorArgb: segment.colorArgb,
      ),
  ];
}

/// Screen-reader summary of the whole chart.
///
/// Example: `Study time per day. Mon 1h 30m, Tue no study, ...`.
String weekChartSemanticsLabel(WeekChartData data) {
  final String days = data.days.map((WeekChartDay day) {
    final String text = day.totalMs <= 0
        ? 'no study'
        : _duration(day.totalMs);
    return '${weekChartWeekday(day.date)} $text';
  }).join(', ');
  return 'Study time per day. $days';
}

String _duration(int milliseconds) =>
    formatDurationShort(Duration(milliseconds: milliseconds));
