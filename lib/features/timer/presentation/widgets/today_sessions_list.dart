import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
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

/// The "Today's sessions" section: header, rows, empty state, or error line.
class TodaySessionsList extends StatelessWidget {
  const TodaySessionsList({
    super.key,
    required this.rows,
    required this.zone,
    this.error,
  });

  final List<TodaySessionRow> rows;
  final ZoneRules zone;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (error != null) {
      return _ErrorLine(message: error!);
    }

    if (rows.isEmpty) {
      return const _EmptyState();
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

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(kSpace24),
      child: Center(
        child: Text(
          'No sessions yet today. Ready when you are.',
          style: AppTextStyles.body.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(kSpace16),
      child: Center(
        child: Text(
          message,
          style: AppTextStyles.body.copyWith(color: theme.colorScheme.error),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
