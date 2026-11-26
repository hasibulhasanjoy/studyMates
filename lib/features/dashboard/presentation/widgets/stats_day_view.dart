import 'package:flutter/material.dart';

import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/stats_breakdown.dart';
import '../../domain/stats_summary.dart';
import 'stats_breakdown_list.dart';
import 'stats_summary_cards.dart';

/// Day mode content: summary, the T-31 session timeline slot, and breakdown.
class StatsDayView extends StatelessWidget {
  /// Creates the Day content.
  const StatsDayView({super.key, required this.summary, required this.plans});

  /// Day totals and session count.
  final DaySummary summary;

  /// Ranked plan rows with their subjects.
  final List<PlanBreakdown> plans;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsSummaryCards(summary: summary),
        const SizedBox(height: kSpace24),
        // T-31: the Day session list/timeline goes in this slot.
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
