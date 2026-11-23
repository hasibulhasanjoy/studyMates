import 'package:flutter/material.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/today_summary.dart';
import 'stacked_study_bar.dart';

/// The "Today" card: label, Display-size amber total, and a stacked bar.
///
/// [totalMs] is null while loading; shows `–` instead of `0m` to avoid a
/// flash of zero (decision D10).
class TodayTotalCard extends StatelessWidget {
  const TodayTotalCard({super.key, required this.totalMs, required this.stack});

  final int? totalMs;
  final List<StackSegment> stack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayText = totalMs == null
        ? '\u2013'
        : formatDurationShort(Duration(milliseconds: totalMs!));

    return Container(
      padding: const EdgeInsets.all(kSpace16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(kRadiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Today',
            style: AppTextStyles.title.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: kSpace8),
          Row(
            children: [
              Text(
                displayText,
                style: AppTextStyles.display.copyWith(
                  color: theme.colorScheme.tertiary,
                ),
              ),
              const SizedBox(width: kSpace8),
              Text(
                totalMs == null ? '' : 'studied',
                style: AppTextStyles.body.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpace12),
          StackedStudyBar(stack: stack, totalMs: totalMs ?? 0),
        ],
      ),
    );
  }
}
