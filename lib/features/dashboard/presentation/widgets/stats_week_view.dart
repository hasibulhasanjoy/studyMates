import 'package:flutter/material.dart';

import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/stats_breakdown.dart';
import '../../domain/stats_summary.dart';
import '../../domain/week_chart_data.dart';
import 'stats_breakdown_list.dart';
import 'stats_summary_cards.dart';
import 'week_bar_chart.dart';

/// Week mode content: summary, the T-29 week chart, and breakdown.
class StatsWeekView extends StatelessWidget {
  /// Creates the Week content.
  const StatsWeekView({
    super.key,
    required this.summary,
    required this.plans,
    this.chartData,
    this.onDayTap,
  }) : assert(chartData == null || onDayTap != null);

  /// Week totals, daily average and best day.
  final WeekSummary summary;

  /// Ranked plan rows with their subjects.
  final List<PlanBreakdown> plans;

  /// The seven-day chart projection, or null while loading / outside Week.
  final WeekChartData? chartData;

  /// Opens one day; required when [chartData] is present.
  final ValueChanged<DateTime>? onDayTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        StatsSummaryCards(summary: summary),
        const SizedBox(height: kSpace24),
        if (chartData != null && !chartData!.isEmpty) ...<Widget>[
          WeekBarChart(data: chartData!, onDayTap: onDayTap!),
          const SizedBox(height: kSpace24),
        ],
        Semantics(
          header: true,
          child: Text('Breakdown', style: AppTextStyles.title),
        ),
        const SizedBox(height: kSpace12),
        StatsBreakdownList(plans: plans),
      ],
    );
  }
}
