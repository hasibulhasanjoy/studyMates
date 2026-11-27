import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/empty_state_copy.dart';
import '../../domain/today_summary.dart';

/// A single row in "Today's sessions": subject, time range, duration.
class TodaySessionRowWidget extends StatelessWidget {
  const TodaySessionRowWidget({
    super.key,
    required this.row,
    required this.zone,
  });

  final TodaySessionRow row;
  final ZoneRules zone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final startWall = zone.toWallClock(row.startedAtMs);
    final endWall = zone.toWallClock(row.endedAtMs);
    final timeFormat = DateFormat('h:mm a');

    return ListTile(
      leading: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: Color(row.colorArgb),
          shape: BoxShape.circle,
        ),
      ),
      title: Text(
        row.title,
        style: AppTextStyles.body.copyWith(color: theme.colorScheme.onSurface),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${timeFormat.format(startWall)} \u2013 ${timeFormat.format(endWall)}',
        style: AppTextStyles.label.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Text(
        formatDurationShort(Duration(milliseconds: row.durationMs)),
        style: AppTextStyles.body.copyWith(
          color: theme.colorScheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// The "Today's sessions" section: header, rows or a shared empty state.
class TodaySessionsList extends StatelessWidget {
  const TodaySessionsList({
    super.key,
    required this.rows,
    required this.zone,
    this.isActive = false,
    this.onAddPastSession,
  });

  final List<TodaySessionRow> rows;
  final ZoneRules zone;

  /// Whether a session is currently running or paused. While active, the
  /// empty state explains that the session appears once it is stopped.
  final bool isActive;

  /// Opens the manual add flow for a session that already happened.
  final VoidCallback? onAddPastSession;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (rows.isEmpty) {
      return AppEmptyState(
        key: const Key('today_sessions_empty'),
        icon: isActive ? Icons.timer_outlined : Icons.menu_book_outlined,
        message: isActive
            ? EmptyStateCopy.todayRunning
            : EmptyStateCopy.todayIdle,
        actionLabel: !isActive && onAddPastSession != null
            ? EmptyStateCopy.addPastSession
            : null,
        onAction: isActive ? null : onAddPastSession,
        compact: true,
        bottomInset: 0,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kSpace16,
            kSpace16,
            kSpace16,
            kSpace8,
          ),
          child: Text(
            "Today's sessions",
            style: AppTextStyles.title.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: rows.length,
          itemBuilder: (_, i) =>
              TodaySessionRowWidget(row: rows[i], zone: zone),
        ),
      ],
    );
  }
}
