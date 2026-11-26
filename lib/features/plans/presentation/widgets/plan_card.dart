import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tokens.dart';
import '../../../dashboard/presentation/entity_total_display.dart';
import '../../../dashboard/presentation/providers/entity_totals_providers.dart';
import '../../domain/plan.dart';

/// One card in the Library list (UI spec §5.10).
///
/// Shows the plan color dot, name, subject count and total time. Archived
/// plans render at reduced opacity with an "Archived" label. The whole card
/// is a tap target that navigates to Plan Detail; the trailing edit button
/// opens the edit sheet via [onEdit].
class PlanCard extends ConsumerWidget {
  const PlanCard({
    super.key,
    required this.plan,
    required this.subjectCount,
    this.onTap,
    this.onEdit,
  });

  /// The plan this card represents.
  final Plan plan;

  /// Number of non-archived subjects under this plan (from one grouped query).
  final int subjectCount;

  /// Called when the whole card is tapped. When `null` the card navigates to
  /// the Plan Detail route using [AppRoutes.planDetailPath].
  final VoidCallback? onTap;

  /// Called when the trailing edit button is tapped.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final AsyncValue<int> total = ref.watch(planTotalMsProvider(plan.id));
    final isArchived = plan.isArchived;

    return Opacity(
      opacity: isArchived ? 0.6 : 1.0,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          leading: Container(
            width: kSpace12,
            height: kSpace12,
            decoration: BoxDecoration(
              color: Color(plan.color),
              shape: BoxShape.circle,
            ),
          ),
          title: Text(
            plan.name,
            style: theme.textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isArchived) const _ArchivedLabel(),
              Text(
                _subjectCountText(subjectCount),
                style: theme.textTheme.bodyMedium,
              ),
              Text(
                formatTotalMs(total),
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
          trailing: IconButton(
            key: const Key('plan_card_edit'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: onEdit,
            iconSize: 24,
            constraints: const BoxConstraints.tightFor(
              width: kMinTouchTarget,
              height: kMinTouchTarget,
            ),
            tooltip: 'Edit plan',
          ),
        ),
      ),
    );
  }
}

/// A small "Archived" label rendered above the subject count on archived
/// plans. Wrapped in its own widget so the test can target it by text.
class _ArchivedLabel extends StatelessWidget {
  const _ArchivedLabel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kSpace8,
        vertical: kSpace4,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: const BorderRadius.all(Radius.circular(kRadiusButton)),
      ),
      child: Text(
        'Archived',
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Subject-count copy: "No subjects", "1 subject", "N subjects".
String _subjectCountText(int count) {
  if (count == 0) return 'No subjects';
  if (count == 1) return '1 subject';
  return '$count subjects';
}