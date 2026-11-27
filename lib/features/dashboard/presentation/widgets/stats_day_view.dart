import 'package:flutter/material.dart';

import '../../../../core/domain/time/date_only.dart';
import '../../../../core/domain/time/study_day.dart';
import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../plans/domain/subject_color.dart';
import '../../../timer/domain/segment.dart';
import '../../domain/day_timeline_layout.dart';
import '../../domain/stats_breakdown.dart';
import '../../domain/stats_result.dart';
import '../../domain/stats_summary.dart';
import 'day_session_tile.dart';
import 'day_timeline.dart';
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
    this.studyDate,
    this.dayStartMinutes,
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

  /// Study day shown by the timeline; null hides the timeline.
  final DateOnly? studyDate;

  /// Day-start minutes for the timeline axis; null hides the timeline.
  final int? dayStartMinutes;

  /// Called when a session row is tapped; opens Session Detail.
  final ValueChanged<DaySessionEntry>? onSessionTap;

  @override
  Widget build(BuildContext context) {
    final ZoneRules? zone = this.zone;
    final bool showSessions = zone != null && sessions.isNotEmpty;
    final DayTimeline? timeline = _timeline(zone);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsSummaryCards(summary: summary),
        if (timeline != null) ...<Widget>[
          const SizedBox(height: kSpace24),
          DayTimelineView(
            timeline: timeline,
            blockColors: _blockColors(),
            zone: zone!,
          ),
        ],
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

  DayTimeline? _timeline(ZoneRules? zone) {
    final DateOnly? studyDate = this.studyDate;
    final int? dayStartMinutes = this.dayStartMinutes;
    if (zone == null || studyDate == null || dayStartMinutes == null) {
      return null;
    }
    if (sessions.isEmpty) return null;
    final ({int start, int end}) range = StudyDay.studyDayRange(
      studyDate,
      dayStartMinutes,
      zone,
    );
    final DayTimeline timeline = DayTimelineLayout.build(
      sessions: <String, List<Segment>>{
        for (final DaySessionEntry item in sessions) item.id: item.segments,
      },
      rangeStartMs: range.start,
      rangeEndMs: range.end,
    );
    return timeline.isEmpty ? null : timeline;
  }

  Map<String, Color> _blockColors() {
    return <String, Color>{
      for (final DaySessionEntry item in sessions)
        for (final Segment segment in item.segments)
          segment.id: Color(
            subjectDisplayColor(item.planColor, item.subjectColor),
          ),
    };
  }
}
