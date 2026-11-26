import 'package:flutter/material.dart';

import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/month_heatmap_data.dart';
import '../../domain/stats_breakdown.dart';
import '../../domain/stats_summary.dart';
import 'month_heatmap.dart';
import 'stats_breakdown_list.dart';
import 'stats_summary_cards.dart';

/// Month mode content: summary cards, the T-30 calendar heatmap, breakdown.
class StatsMonthView extends StatelessWidget {
  /// Creates the Month content.
  const StatsMonthView({
    super.key,
    required this.summary,
    required this.plans,
    this.heatmap,
    this.onDayTap,
  }) : assert(heatmap == null || onDayTap != null);

  /// Month total.
  final MonthSummary summary;

  /// Ranked plan rows with their subjects.
  final List<PlanBreakdown> plans;

  /// The month grid, or null while the Month result is not available.
  final MonthHeatmapData? heatmap;

  /// Opens one day; required when [heatmap] is present.
  final ValueChanged<DateTime>? onDayTap;

  @override
  Widget build(BuildContext context) {
    final MonthHeatmapData? heatmapData = heatmap;
    final ValueChanged<DateTime>? tap = onDayTap;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        StatsSummaryCards(summary: summary),
        const SizedBox(height: kSpace24),
        if (heatmapData != null && tap != null) ...<Widget>[
          MonthHeatmap(data: heatmapData, onDayTap: tap),
          const SizedBox(height: kSpace24),
        ],
        if (plans.isNotEmpty) ...<Widget>[
          Semantics(
            header: true,
            child: Text('Breakdown', style: AppTextStyles.title),
          ),
          const SizedBox(height: kSpace12),
          StatsBreakdownList(plans: plans),
        ],
      ],
    );
  }
}
