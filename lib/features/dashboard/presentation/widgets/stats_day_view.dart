import 'package:flutter/material.dart';

import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/stats_breakdown.dart';
import '../../domain/stats_result.dart';
import '../../domain/stats_summary.dart';
import 'day_session_tile.dart';
import 'stats_breakdown_list.dart';
import 'stats_summary_cards.dart';

/// Day mode content: summary, breakdown, then the session list.
///
/// The session list is optional so the widget stays provider-free and can still
/// be laid out in isolation (T-31). Stats passes the same [DaySessionEntry]
/// list that Day Detail renders, so a session opens from either place.
class StatsDayView extends StatelessWidget {
  /// Creates the Day content.
  const StatsDayView({
    super.key,
    required this.summary,
    required this.plans,
    this.sessions = const <DaySessionEntry>[],
    this.zone,
    this.onSessionTap,
  });

  /// Day totals and session count.
  final DaySummary summary;

  /// Ranked plan rows with their subjects.
  final List<PlanBreakdown> plans;

  /// The day's COMPLETED sessions, ordered by start time and id.
  final List<DaySessionEntry> sessions;

  /// Zone for the rows' time ranges; sessions are hidden while this is null.
  final ZoneRules? zone;

  /// Called when a session row is tapped; opens Session Detail.
  final ValueChanged<DaySessionEntry>? onSessionTap;

  @override
  Widget build(BuildContext context) {
    final ZoneRules? zone = this.zone;
    final bool showSessions = zone != null && sessions.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsSummaryCards(summary: summary),
        const SizedBox(height: kSpace24),
        Semantics(
          header: true,
          child: Text('Breakdown', style: AppTextStyles.title),
        ),
        const SizedBox(height: kSpace12),
        StatsBreakdownList(plans: plans),
        if (showSessions) ...<Widget>[
          const SizedBox(height: kSpace24),
          Semantics(
            header: true,
            child: Text('Sessions', style: AppTextStyles.title),
          ),
          const SizedBox(height: kSpace12),
          for (final DaySessionEntry item in sessions)
            Padding(
              padding: const EdgeInsets.only(bottom: kLogRowGap),
              child: DaySessionTile(
                key: ValueKey<String>('day-session-${item.id}'),
                item: item,
                zone: zone,
                onTap: onSessionTap == null
                    ? null
                    : () => onSessionTap!(item),
              ),
            ),
        ],
      ],
    );
  }
}
