import 'package:flutter/material.dart';

import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/stats_breakdown.dart';
import '../../domain/stats_summary.dart';
import 'stats_breakdown_list.dart';
import 'stats_summary_cards.dart';

/// Month mode content: summary, the T-30 heatmap slot, and breakdown.
class StatsMonthView extends StatelessWidget {
  /// Creates the Month content.
  const StatsMonthView({super.key, required this.summary, required this.plans});

  /// Month total.
  final MonthSummary summary;

  /// Ranked plan rows with their subjects.
  final List<PlanBreakdown> plans;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsSummaryCards(summary: summary),
        const SizedBox(height: kSpace24),
        // T-30: the month heatmap goes in this slot.
        const SizedBox.shrink(),
        const SizedBox(height: kSpace24),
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
