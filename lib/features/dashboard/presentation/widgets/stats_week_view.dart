import 'package:flutter/material.dart';

import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/stats_breakdown.dart';
import '../../domain/stats_summary.dart';
import 'stats_breakdown_list.dart';
import 'stats_summary_cards.dart';

/// Week mode content: summary, the T-29 week chart slot, and breakdown.
class StatsWeekView extends StatelessWidget {
  /// Creates the Week content.
  const StatsWeekView({super.key, required this.summary, required this.plans});

  /// Week totals, daily average and best day.
  final WeekSummary summary;

  /// Ranked plan rows with their subjects.
  final List<PlanBreakdown> plans;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsSummaryCards(summary: summary),
        const SizedBox(height: kSpace24),
        // T-29: the week bar chart goes in this slot.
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
