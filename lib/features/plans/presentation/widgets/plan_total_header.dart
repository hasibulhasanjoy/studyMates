import 'package:flutter/material.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/plan.dart';

/// The Plan Detail header (UI spec §5.10): plan color, name and total time,
/// with an empty area reserved for the 7-day sparkline.
///
/// The total is the placeholder `0m` and the sparkline area is empty until
/// T-32 replaces them. The sparkline lives in [_SparklinePlaceholder] so T-32
/// swaps only that widget.
class PlanTotalHeader extends StatelessWidget {
  const PlanTotalHeader({super.key, required this.plan});

  /// The plan shown in the header.
  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  key: const Key('plan_header_color_dot'),
                  width: kSpace12,
                  height: kSpace12,
                  decoration: BoxDecoration(
                    color: Color(plan.color),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: kSpace12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        plan.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      if (plan.isArchived) ...[
                        const SizedBox(height: kSpace4),
                        Text(
                          'Archived',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: kSpace8),
                Text(
                  formatDurationShort(Duration.zero),
                  style: theme.textTheme.headlineSmall,
                ),
              ],
            ),
            const SizedBox(height: kSpace16),
            const _SparklinePlaceholder(),
          ],
        ),
      ),
    );
  }
}

/// An empty box reserved for the 7-day sparkline. T-32 swaps this content.
class _SparklinePlaceholder extends StatelessWidget {
  const _SparklinePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('plan_total_sparkline'),
      width: double.infinity,
      height: kSpace32,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: const BorderRadius.all(Radius.circular(kRadiusButton)),
      ),
    );
  }
}
