/// Month view heatmap calendar (ticket T-30, UI spec §5.8 Month).
///
/// Pure presentation: it paints an already-built [MonthHeatmapData] and
/// reports a tapped day. Calendar and intensity rules live in
/// `domain/month_heatmap_data.dart`; colours live in `heatmap_palette.dart`.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/month_heatmap_data.dart';
import '../heatmap_palette.dart';

/// Friendly line under an empty month (functional spec FR-DSH-12).
const String kMonthHeatmapEmptyText = 'No study time this month yet.';

/// Legend word before the swatches.
const String kMonthHeatmapLessLabel = 'Less';

/// Legend word after the swatches.
const String kMonthHeatmapMoreLabel = 'More';

/// The single accessibility label of the legend row.
const String kMonthHeatmapLegendSemantics = 'Less to more study time';

/// `M`, `T`, `W` … for an ISO weekday number (1 = Monday .. 7 = Sunday).
String heatmapWeekdayLabel(int weekday) {
  // 1 January 2024 is a Monday, so day `weekday` is that weekday.
  return DateFormat('EEEEE').format(DateTime(2024, 1, weekday));
}

/// Accessibility and tooltip text for [cell], for example
/// `Tue 10 Nov, 2h 30m` or `Tue 10 Nov, no study`. Today is marked with a
/// trailing `, today`.
String heatmapDayLabel(HeatmapCell cell) {
  final DateTime? date = cell.date;
  if (date == null) return '';
  final String day = DateFormat('EEE d MMM').format(date);
  final String time = cell.totalMs > 0
      ? formatDurationShort(Duration(milliseconds: cell.totalMs))
      : 'no study';
  final String today = cell.isToday ? ', today' : '';
  return '$day, $time$today';
}

/// A month rendered as a calendar grid of study-intensity cells.
class MonthHeatmap extends StatelessWidget {
  /// Creates the calendar for [data]; taps report the date through
  /// [onDayTap].
  const MonthHeatmap({super.key, required this.data, required this.onDayTap});

  /// The month grid to draw.
  final MonthHeatmapData data;

  /// Called with the tapped day when it is not in the future.
  final ValueChanged<DateTime> onDayTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppColors appColors = context.appColors;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _WeekdayHeader(
              weekdayOrder: data.weekdayOrder,
              color: appColors.textSecondary,
            ),
            const SizedBox(height: kHeatmapHeaderGap),
            for (final List<HeatmapCell> week in data.weeks)
              _WeekRow(week: week, onDayTap: onDayTap),
            const SizedBox(height: kHeatmapLegendTopGap),
            _HeatmapLegend(
              scheme: scheme,
              labelColor: appColors.textSecondary,
            ),
            if (!data.hasData) ...[
              const SizedBox(height: kHeatmapEmptyTextTopGap),
              Text(
                kMonthHeatmapEmptyText,
                style: AppTextStyles.body.copyWith(
                  color: appColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader({required this.weekdayOrder, required this.color});

  final List<int> weekdayOrder;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final int weekday in weekdayOrder)
          Expanded(
            child: Center(
              child: Text(
                heatmapWeekdayLabel(weekday),
                key: ValueKey<String>('heatmap-weekday-$weekday'),
                style: AppTextStyles.label.copyWith(color: color),
              ),
            ),
          ),
      ],
    );
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.week, required this.onDayTap});

  final List<HeatmapCell> week;
  final ValueChanged<DateTime> onDayTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final HeatmapCell cell in week)
          Expanded(
            child: _HeatmapDayCell(cell: cell, onDayTap: onDayTap),
          ),
      ],
    );
  }
}

class _HeatmapDayCell extends StatelessWidget {
  const _HeatmapDayCell({required this.cell, required this.onDayTap});

  final HeatmapCell cell;
  final ValueChanged<DateTime> onDayTap;

  @override
  Widget build(BuildContext context) {
    final DateTime? date = cell.date;
    if (date == null) {
      return const SizedBox(height: kHeatmapCellHeight);
    }

    final ColorScheme scheme = Theme.of(context).colorScheme;
    final BorderRadius radius = BorderRadius.circular(kRadiusButton);
    final String label = heatmapDayLabel(cell);
    final String dateKey = _dateKey(date);

    final Widget box = AnimatedContainer(
      key: ValueKey<String>('heatmap-day-$dateKey-box'),
      duration: kMotionMedium,
      curve: kMotionCurveTransition,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: heatmapCellColor(scheme, cell.level),
        borderRadius: radius,
        border: cell.isToday
            ? Border.all(
                color: scheme.tertiary,
                width: kHeatmapTodayBorderWidth,
              )
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: cell.isTappable ? () => onDayTap(date) : null,
          borderRadius: radius,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ExcludeSemantics(
                child: Text(
                  '${date.day}',
                  style: AppTextStyles.label.copyWith(
                    color: heatmapTextColor(scheme, cell.level),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return SizedBox(
      key: ValueKey<String>('heatmap-day-$dateKey'),
      height: kHeatmapCellHeight,
      child: Padding(
        padding: const EdgeInsets.all(kHeatmapCellGap),
        child: Semantics(
          container: true,
          button: cell.isTappable,
          label: label,
          child: Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: cell.isFuture
                ? Opacity(opacity: kHeatmapFutureOpacity, child: box)
                : box,
          ),
        ),
      ),
    );
  }
}

class _HeatmapLegend extends StatelessWidget {
  const _HeatmapLegend({required this.scheme, required this.labelColor});

  final ColorScheme scheme;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    final TextStyle labelStyle = AppTextStyles.label.copyWith(
      color: labelColor,
    );
    return Semantics(
      container: true,
      label: kMonthHeatmapLegendSemantics,
      child: ExcludeSemantics(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            Text(kMonthHeatmapLessLabel, style: labelStyle),
            const SizedBox(width: kHeatmapLegendLabelGap),
            for (int level = 0; level <= kHeatmapMaxLevel; level++) ...[
              if (level > 0)
                const SizedBox(width: kHeatmapLegendSwatchGap),
              Container(
                key: ValueKey<String>('heatmap-legend-$level'),
                width: kHeatmapLegendSwatchSize,
                height: kHeatmapLegendSwatchSize,
                decoration: BoxDecoration(
                  color: heatmapCellColor(scheme, level),
                  borderRadius: BorderRadius.circular(kSpace4),
                ),
              ),
            ],
            const SizedBox(width: kHeatmapLegendLabelGap),
            Text(kMonthHeatmapMoreLabel, style: labelStyle),
          ],
        ),
      ),
    );
  }
}

String _dateKey(DateTime date) {
  final String month = date.month.toString().padLeft(2, '0');
  final String day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}
