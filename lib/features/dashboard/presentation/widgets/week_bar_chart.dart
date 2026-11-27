import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/chart_axis_scale.dart';
import '../../domain/week_chart_data.dart';
import 'week_chart_formatters.dart';
import 'week_chart_legend.dart';

/// Card title above the week chart.
const String kWeekChartTitle = 'Study time per day';

/// The T-29 Week view: seven stacked study-time bars, one per day.
///
/// Pure presentation: it receives already-projected [WeekChartData] and
/// reports a tapped day through [onDayTap]. Navigation, data loading and
/// empty/error handling stay with the Stats screen.
class WeekBarChart extends StatelessWidget {
  /// Creates the chart.
  const WeekBarChart({
    super.key,
    required this.data,
    required this.onDayTap,
    this.animationDuration = kMotionLong,
  });

  /// Seven days and their plan stacks.
  final WeekChartData data;

  /// Called with the tapped day's date.
  final ValueChanged<DateTime> onDayTap;

  /// Bar growth animation; tests pass [Duration.zero].
  final Duration animationDuration;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppColors appColors = context.appColors;
    final ChartAxisScale scale = ChartAxisScale.forMaxMinutes(
      data.maxDayMs / Duration.millisecondsPerMinute,
    );
    final double yAxisWidth =
        kStatsChartYAxisWidth * MediaQuery.textScalerOf(context).scale(1);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(kWeekChartTitle, style: AppTextStyles.title),
            const SizedBox(height: kSpace16),
            Semantics(
              label: weekChartSemanticsLabel(data),
              container: true,
              child: ExcludeSemantics(
                child: SizedBox(
                  height: kStatsChartHeight,
                  child: LayoutBuilder(
                    builder: (
                      BuildContext context,
                      BoxConstraints constraints,
                    ) {
                      final int dayCount = data.days.length;
                      final double slotWidth =
                          constraints.maxWidth / dayCount;
                      final double barWidth =
                          (slotWidth * kStatsChartBarWidthFactor).clamp(
                            kStatsChartBarMinWidth,
                            kStatsChartBarMaxWidth,
                          );
                      final double plotWidth =
                          constraints.maxWidth - yAxisWidth;
                      final double gap =
                          ((plotWidth - (dayCount * barWidth)) /
                                  (dayCount + 1))
                              .clamp(0.0, double.infinity);

                      return BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceEvenly,
                          minY: 0,
                          maxY: scale.maxY,
                          barGroups: <BarChartGroupData>[
                            for (int i = 0; i < dayCount; i++)
                              _group(
                                index: i,
                                day: data.days[i],
                                scale: scale,
                                barWidth: barWidth,
                                scheme: scheme,
                              ),
                          ],
                          borderData: FlBorderData(show: false),
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            horizontalInterval: scale.interval,
                            getDrawingHorizontalLine: (double value) =>
                                FlLine(
                                  color: scheme.outline.withValues(
                                    alpha: kStatsChartGridAlpha / 255,
                                  ),
                                  strokeWidth:
                                      kStatsChartGridStrokeWidth,
                                ),
                          ),
                          titlesData: _titlesData(
                            data: data,
                            scale: scale,
                            scheme: scheme,
                            appColors: appColors,
                            yAxisWidth: yAxisWidth,
                          ),
                          barTouchData: _touchData(
                            data: data,
                            scale: scale,
                            scheme: scheme,
                            gap: gap,
                          ),
                        ),
                        key: const Key('weekBarChart'),
                        duration: animationDuration,
                        curve: kMotionCurveTransition,
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: kSpace12),
            WeekChartLegend(plans: data.plans),
          ],
        ),
      ),
    );
  }

  BarChartGroupData _group({
    required int index,
    required WeekChartDay day,
    required ChartAxisScale scale,
    required double barWidth,
    required ColorScheme scheme,
  }) {
    final List<BarChartRodStackItem> stack = <BarChartRodStackItem>[];
    int cumulativeMs = 0;
    for (final WeekChartSegment segment in day.segments) {
      final double fromY =
          cumulativeMs / Duration.millisecondsPerMinute;
      cumulativeMs += segment.durationMs;
      final double toY = cumulativeMs / Duration.millisecondsPerMinute;
      stack.add(BarChartRodStackItem(fromY, toY, Color(segment.colorArgb)));
    }

    final double totalMinutes = day.totalMs / Duration.millisecondsPerMinute;
    return BarChartGroupData(
      x: index,
      barRods: <BarChartRodData>[
        BarChartRodData(
          fromY: 0,
          toY: totalMinutes,
          width: barWidth,
          color: day.segments.isEmpty
              ? scheme.surfaceContainerHighest
              : Color(day.segments.first.colorArgb),
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(kStatsChartBarRadius),
          ),
          rodStackItems: stack,
          backDrawRodData: BackgroundBarChartRodData(
            show: true,
            fromY: 0,
            toY: scale.maxY,
            color: scheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }

  FlTitlesData _titlesData({
    required WeekChartData data,
    required ChartAxisScale scale,
    required ColorScheme scheme,
    required AppColors appColors,
    required double yAxisWidth,
  }) {
    return FlTitlesData(
      topTitles: const AxisTitles(),
      rightTitles: const AxisTitles(),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: yAxisWidth,
          interval: scale.interval,
          getTitlesWidget: (double value, TitleMeta meta) {
            if (value < 0 || value > scale.maxY) {
              return const SizedBox.shrink();
            }
            return SideTitleWidget(
              meta: meta,
              space: kSpace4,
              child: Text(
                formatAxisMinutes(value),
                maxLines: 1,
                softWrap: false,
                style: AppTextStyles.label.copyWith(
                  color: appColors.textSecondary,
                ),
              ),
            );
          },
        ),
      ),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: kStatsChartXAxisHeight,
          interval: 1,
          getTitlesWidget: (double value, TitleMeta meta) {
            final int index = value.round();
            if (index < 0 || index >= data.days.length) {
              return const SizedBox.shrink();
            }
            final WeekChartDay day = data.days[index];
            return SideTitleWidget(
              meta: meta,
              space: kSpace4,
              child: Text(
                weekChartWeekday(day.date),
                maxLines: 1,
                softWrap: false,
                style: AppTextStyles.label.copyWith(
                  color: day.isSelectedEnd
                      ? scheme.primary
                      : appColors.textSecondary,
                  fontWeight: day.isSelectedEnd
                      ? FontWeight.w600
                      : FontWeight.w500,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  BarTouchData _touchData({
    required WeekChartData data,
    required ChartAxisScale scale,
    required ColorScheme scheme,
    required double gap,
  }) {
    return BarTouchData(
      enabled: true,
      allowTouchBarBackDraw: true,
      handleBuiltInTouches: true,
      touchExtraThreshold: EdgeInsets.only(
        left: gap / 2,
        right: gap / 2,
        top: kStatsChartTouchExtra,
        bottom: kStatsChartTouchExtra,
      ),
      touchCallback: (FlTouchEvent event, BarTouchResponse? response) {
        if (event is! FlTapUpEvent) return;
        final BarTouchedSpot? spot = response?.spot;
        if (spot == null) return;
        final int index = spot.touchedBarGroupIndex;
        if (index < 0 || index >= data.days.length) return;
        onDayTap(data.days[index].date);
      },
      touchTooltipData: BarTouchTooltipData(
        getTooltipColor: (BarChartGroupData group) =>
            scheme.surfaceContainerHighest,
        tooltipBorder: BorderSide(color: scheme.outlineVariant),
        tooltipBorderRadius: BorderRadius.circular(kRadiusButton),
        tooltipPadding: const EdgeInsets.symmetric(
          horizontal: kSpace12,
          vertical: kSpace8,
        ),
        tooltipMargin: kSpace8,
        maxContentWidth: kStatsChartTooltipMaxWidth,
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        getTooltipItem: (
          BarChartGroupData group,
          int groupIndex,
          BarChartRodData rod,
          int rodIndex,
        ) {
          if (groupIndex < 0 || groupIndex >= data.days.length) {
            return null;
          }
          return _tooltipItem(data.days[groupIndex], scheme);
        },
      ),
    );
  }

  BarTooltipItem _tooltipItem(WeekChartDay day, ColorScheme scheme) {
    final TextStyle base = AppTextStyles.label.copyWith(
      color: scheme.onSurface,
    );
    final List<TextSpan> spans = <TextSpan>[
      TextSpan(
        text: weekChartTooltipTitle(day.date),
        style: base.copyWith(fontWeight: FontWeight.w600),
      ),
    ];

    for (final WeekChartTooltipLine line in weekChartTooltipLines(day)) {
      spans.add(TextSpan(text: '\n', style: base));
      final bool isTotal = line.label == kWeekChartTotalLabel;
      spans.add(
        TextSpan(
          text: line.label,
          style: base.copyWith(
            color: line.colorArgb == null
                ? (isTotal ? scheme.onSurface : scheme.onSurfaceVariant)
                : Color(line.colorArgb!),
            fontWeight: isTotal ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      );
      if (line.durationText.isNotEmpty) {
        spans.add(
          TextSpan(
            text: '  ${line.durationText}',
            style: base.copyWith(fontWeight: FontWeight.w600),
          ),
        );
      }
    }

    return BarTooltipItem('', base, children: spans, textAlign: TextAlign.left);
  }
}
