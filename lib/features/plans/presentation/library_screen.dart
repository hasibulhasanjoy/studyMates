import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/empty_state_copy.dart';
import '../domain/plan.dart';
import '../domain/plan_with_subject_count.dart';
import 'providers/library_providers.dart';
import 'widgets/plan_card.dart';
import 'widgets/plan_subject_edit_sheet.dart';

/// Library: the list of plans (UI spec §5.10).
///
/// Cards show the plan color, name, subject count and total time. Archived
/// plans are hidden behind the "Show archived" toggle. The FAB adds a plan,
/// and each card's edit button opens the shared Add/Edit sheet.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final showArchived = ref.watch(showArchivedProvider);
    final plans = ref.watch(libraryPlansProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Library', style: theme.textTheme.headlineSmall),
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            key: const Key('show_archived_toggle'),
            tooltip: showArchived ? 'Hide archived' : 'Show archived',
            isSelected: showArchived,
            icon: const Icon(Icons.archive_outlined),
            selectedIcon: const Icon(Icons.archive),
            onPressed: () => ref.read(showArchivedProvider.notifier).toggle(),
          ),
          const SizedBox(width: kSpace8),
        ],
      ),
      body: plans.when(
        data: (entries) => entries.isEmpty
            ? AppEmptyState(
                key: const Key('library_empty'),
                icon: Icons.folder_open_outlined,
                message: EmptyStateCopy.libraryNoPlans,
                actionLabel: EmptyStateCopy.addPlan,
                onAction: () => _openCreatePlan(context),
              )
            : _PlanList(
                entries: entries,
                showArchived: showArchived,
                onOpen: (plan) =>
                    context.push(AppRoutes.planDetailPath(plan.id)),
                onEdit: (plan) => _openEditPlan(context, plan),
              ),
        loading: () => const AppLoading(key: Key('library_loading')),
        error: (error, stackTrace) => AppErrorState(
          key: const Key('library_error'),
          error: error,
          stackTrace: stackTrace,
          onRetry: () => ref.invalidate(libraryPlansProvider),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_plan_fab'),
        tooltip: 'Add plan',
        onPressed: () => _openCreatePlan(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _openCreatePlan(BuildContext context) {
    showPlanSubjectEditSheet(context, null);
  }

  void _openEditPlan(BuildContext context, Plan plan) {
    showPlanSubjectEditSheet(context, null, plan: plan);
  }
}

/// The scrollable list of plan cards.
class _PlanList extends StatelessWidget {
  const _PlanList({
    required this.entries,
    required this.showArchived,
    required this.onOpen,
    required this.onEdit,
  });

  final List<PlanWithSubjectCount> entries;
  final bool showArchived;
  final ValueChanged<Plan> onOpen;
  final ValueChanged<Plan> onEdit;

  @override
  Widget build(BuildContext context) {
    final bool hasArchived = entries.any((entry) => entry.plan.isArchived);
    final bool showNothingArchived = showArchived && !hasArchived;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        kScreenPaddingH,
        kSpace16,
        kScreenPaddingH,
        kSpace32,
      ),
      itemCount: entries.length + (showNothingArchived ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: kSpace12),
      itemBuilder: (context, index) {
        if (index == entries.length) {
          return const AppEmptyState(
            key: Key('library_no_archived'),
            icon: Icons.archive_outlined,
            message: EmptyStateCopy.libraryNoArchived,
            compact: true,
            bottomInset: 0,
          );
        }

        final entry = entries[index];
        return PlanCard(
          key: ValueKey('plan_card_${entry.plan.id}'),
          plan: entry.plan,
          subjectCount: entry.subjectCount,
          onTap: () => onOpen(entry.plan),
          onEdit: () => onEdit(entry.plan),
        );
      },
    );
  }
}
