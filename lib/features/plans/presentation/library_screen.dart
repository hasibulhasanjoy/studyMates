import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/tokens.dart';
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
            ? _EmptyLibrary(onAdd: () => _openCreatePlan(context))
            : _PlanList(
                entries: entries,
                onOpen: (plan) =>
                    context.push(AppRoutes.planDetailPath(plan.id)),
                onEdit: (plan) => _openEditPlan(context, plan),
              ),
        loading: () => const _LibraryLoading(),
        error: (error, stackTrace) => const _LibraryError(),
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
    required this.onOpen,
    required this.onEdit,
  });

  final List<PlanWithSubjectCount> entries;
  final ValueChanged<Plan> onOpen;
  final ValueChanged<Plan> onEdit;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        kScreenPaddingH,
        kSpace16,
        kScreenPaddingH,
        kSpace32,
      ),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: kSpace12),
      itemBuilder: (context, index) {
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

/// Shown while the plan stream has not emitted yet.
class _LibraryLoading extends StatelessWidget {
  const _LibraryLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      key: Key('library_loading'),
      child: SizedBox(
        width: kSpace32,
        height: kSpace32,
        child: CircularProgressIndicator(),
      ),
    );
  }
}

/// Shown when the plan stream fails. The raw error is never displayed.
class _LibraryError extends StatelessWidget {
  const _LibraryError();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      key: const Key('library_error'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: theme.colorScheme.error),
            const SizedBox(height: kSpace16),
            Text(
              'Something went wrong while loading your plans.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when there are no plans at all (edge case: General normally exists).
class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      key: const Key('library_empty'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.folder_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: kSpace16),
            Text(
              'No plans yet. Add your first one.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: kSpace24),
            FilledButton(
              key: const Key('empty_add_plan_button'),
              onPressed: onAdd,
              child: const Text('Add plan'),
            ),
          ],
        ),
      ),
    );
  }
}
