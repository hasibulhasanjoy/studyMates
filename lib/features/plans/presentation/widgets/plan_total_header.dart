import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tokens.dart';
import '../../../dashboard/domain/plan_sparkline.dart';
import '../../../dashboard/presentation/entity_total_display.dart';
import '../../../dashboard/presentation/providers/entity_totals_providers.dart';
import '../../../dashboard/presentation/widgets/study_sparkline.dart';
import '../../domain/plan.dart';

/// The Plan Detail header (UI spec §5.10): plan color, name, lifetime total
/// and the seven-day sparkline.
///
/// Both numbers come from the StatsCalculator-backed providers in
/// `entity_totals_providers.dart`; while they load (or when they fail) the
/// total renders as [kUnknownTotal] and the sparkline area stays empty.
class PlanTotalHeader extends ConsumerWidget {
  const PlanTotalHeader({super.key, required this.plan});

  /// The plan shown in the header.
  final Plan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final AsyncValue<int> total = ref.watch(planTotalMsProvider(plan.id));
    final AsyncValue<List<SparklinePoint>> sparkline = ref.watch(
      planSparklineProvider(plan.id),
    );
    final List<SparklinePoint>? points = sparkline.asData?.value;
    final Color planColor = Color(plan.color);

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
                    color: planColor,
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
                  formatTotalMs(total),
                  key: const Key('plan_total_value'),
                  style: theme.textTheme.headlineSmall,
                ),
              ],
            ),
            const SizedBox(height: kSpace16),
            SizedBox(
              key: const Key('plan_total_sparkline'),
              height: kSparklineMinHeight,
              width: double.infinity,
              child: points == null
                  ? const SizedBox.shrink()
                  : StudySparkline(points: points, color: planColor),
            ),
          ],
        ),
      ),
    );
  }
}
