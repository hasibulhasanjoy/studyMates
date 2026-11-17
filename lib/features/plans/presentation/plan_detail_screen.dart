import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/tokens.dart';
import '../domain/plan.dart';
import '../domain/subject.dart';
import 'plan_delete_flow.dart';
import 'plan_error_messages.dart';
import 'providers/library_providers.dart';
import 'providers/plan_detail_providers.dart';
import 'providers/plan_subject_edit_controller.dart';
import 'widgets/plan_subject_edit_sheet.dart';
import 'widgets/plan_total_header.dart';
import 'widgets/subject_list_tile.dart';
import 'widgets/subjects_empty_state.dart';

/// Plan Detail: total, subjects, the archived toggle and its actions
/// (UI spec §5.10).
///
/// Watches the plan and its subjects by id, so renames, additions and archive
/// changes update live. Subject rows open Subject Detail.
class PlanDetailScreen extends ConsumerStatefulWidget {
  const PlanDetailScreen({super.key, required this.planId});

  final String planId;

  @override
  ConsumerState<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends ConsumerState<PlanDetailScreen> {
  bool _showArchived = false;
  bool _hasSeenPlan = false;

  @override
  Widget build(BuildContext context) {
    final planAsync = ref.watch(planByIdProvider(widget.planId));
    final subjectsAsync = ref.watch(subjectsOfPlanProvider(widget.planId));

    return planAsync.when(
      loading: () => _DetailScaffold(
        body: const _DetailLoading(key: Key('plan_detail_loading')),
      ),
      error: (error, stackTrace) => _DetailScaffold(
        body: const _DetailError(
          key: Key('plan_detail_error'),
          message: 'Something went wrong while loading this plan.',
        ),
      ),
      data: (plan) {
        if (plan == null) {
          if (_hasSeenPlan) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && context.canPop()) {
                context.pop();
              }
            });
            return const Scaffold(body: SizedBox.shrink());
          }
          return _DetailScaffold(
            body: _DetailNotFound(
              key: const Key('plan_detail_not_found'),
              message: 'Plan not found.',
            ),
          );
        }
        _hasSeenPlan = true;

        return Scaffold(
          appBar: _buildAppBar(context, plan),
          body: subjectsAsync.when(
            loading: () => const _DetailLoading(
              key: Key('plan_detail_subjects_loading'),
            ),
            error: (error, stackTrace) => const _DetailError(
              key: Key('plan_detail_subjects_error'),
              message: 'Something went wrong while loading the subjects.',
            ),
            data: (subjects) => _PlanDetailBody(
              plan: plan,
              subjects: subjects,
              showArchived: _showArchived,
              onAddSubject: () => _openAddSubject(plan),
            ),
          ),
          floatingActionButton: plan.isArchived
              ? null
              : FloatingActionButton(
                  key: const Key('add_subject_fab'),
                  tooltip: 'Add subject',
                  onPressed: () => _openAddSubject(plan),
                  child: const Icon(Icons.add),
                ),
        );
      },
    );
  }

  Future<void> _openAddSubject(Plan plan) async {
    await showPlanSubjectEditSheet(
      context,
      plan.id,
      lockParentPlan: true,
    );
  }

  Future<void> _openEditPlan(Plan plan) async {
    await showPlanSubjectEditSheet(context, null, plan: plan);
  }

  Future<void> _toggleArchive(Plan plan) async {
    try {
      await ref
          .read(planRepositoryProvider)
          .setPlanArchived(plan.id, archived: !plan.isArchived);
    } catch (error) {
      if (!mounted) return;
      _showMessage(planErrorMessage(error));
    }
  }

  Future<void> _deletePlan(Plan plan) async {
    final controller = PlanSubjectEditController(
      mode: EditMode.planEdit,
      planRepository: ref.read(planRepositoryProvider),
      subjectRepository: ref.read(subjectRepositoryProvider),
      existingPlan: plan,
    );

    final outcome = await showDeleteWithArchiveFallback(
      context: context,
      delete: controller.delete,
      archive: () async {
        try {
          await ref
              .read(planRepositoryProvider)
              .setPlanArchived(plan.id, archived: true);
          return true;
        } catch (error) {
          if (mounted) _showMessage(planErrorMessage(error));
          return false;
        }
      },
    );
    controller.dispose();

    if (!mounted) return;
    if (outcome == DeleteFlowOutcome.deleted) {
      context.pop();
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, Plan plan) {
    final theme = Theme.of(context);

    return AppBar(
      title: Text(
        plan.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.headlineSmall,
      ),
      centerTitle: false,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => context.pop(),
      ),
      actions: [
        IconButton(
          key: const Key('plan_edit_action'),
          tooltip: 'Edit plan',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => _openEditPlan(plan),
        ),
        if (!plan.isDefault)
          SizedBox(
            width: kMinTouchTarget,
            height: kMinTouchTarget,
            child: PopupMenuButton<_PlanMenuAction>(
              key: const Key('plan_overflow_menu'),
              tooltip: 'More',
              icon: const Icon(Icons.more_vert),
              onSelected: (action) {
                switch (action) {
                  case _PlanMenuAction.archive:
                    _toggleArchive(plan);
                  case _PlanMenuAction.delete:
                    _deletePlan(plan);
                }
              },
              itemBuilder: (menuContext) => [
                PopupMenuItem<_PlanMenuAction>(
                  key: const Key('plan_archive_menu_item'),
                  value: _PlanMenuAction.archive,
                  child: Text(plan.isArchived ? 'Unarchive' : 'Archive'),
                ),
                PopupMenuItem<_PlanMenuAction>(
                  key: const Key('plan_delete_menu_item'),
                  value: _PlanMenuAction.delete,
                  child: const Text('Delete plan'),
                ),
              ],
            ),
          ),
        IconButton(
          key: const Key('plan_show_archived_toggle'),
          tooltip: _showArchived ? 'Hide archived' : 'Show archived',
          isSelected: _showArchived,
          icon: const Icon(Icons.archive_outlined),
          selectedIcon: const Icon(Icons.archive),
          onPressed: () => setState(() => _showArchived = !_showArchived),
        ),
        const SizedBox(width: kSpace8),
      ],
    );
  }
}

/// The loaded plan body: header, "Subjects" section and the subject rows.
class _PlanDetailBody extends StatelessWidget {
  const _PlanDetailBody({
    required this.plan,
    required this.subjects,
    required this.showArchived,
    required this.onAddSubject,
  });

  final Plan plan;
  final List<Subject> subjects;
  final bool showArchived;
  final VoidCallback onAddSubject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = subjects.where((subject) => !subject.isArchived).toList();
    final archived = subjects.where((subject) => subject.isArchived).toList();
    final visible = showArchived ? [...active, ...archived] : active;

    return ListView(
      key: const Key('plan_detail_list'),
      padding: const EdgeInsets.fromLTRB(
        kScreenPaddingH,
        kSpace16,
        kScreenPaddingH,
        kSpace32,
      ),
      children: [
        PlanTotalHeader(plan: plan),
        const SizedBox(height: kSpace24),
        Text('Subjects', style: theme.textTheme.titleMedium),
        const SizedBox(height: kSpace8),
        if (visible.isEmpty)
          SubjectsEmptyState(
            onAddSubject: plan.isArchived ? null : onAddSubject,
          )
        else
          ...visible.map(
            (subject) => SubjectListTile(
              key: ValueKey('subject_tile_${subject.id}'),
              subject: subject,
              planColor: plan.color,
              onTap: () => context.push(
                AppRoutes.subjectDetailPath(plan.id, subject.id),
              ),
            ),
          ),
      ],
    );
  }
}

/// The Plan Detail overflow menu actions.
enum _PlanMenuAction { archive, delete }

/// Scaffold used while the plan itself is loading or failed.
class _DetailScaffold extends StatelessWidget {
  const _DetailScaffold({required this.body});

  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: body,
    );
  }
}

/// Centered progress indicator for the plan or subject streams.
class _DetailLoading extends StatelessWidget {
  const _DetailLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: kSpace32,
        height: kSpace32,
        child: CircularProgressIndicator(),
      ),
    );
  }
}

/// Friendly error state; the raw error is never displayed.
class _DetailError extends StatelessWidget {
  const _DetailError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: theme.colorScheme.error),
            const SizedBox(height: kSpace16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when the route id is unknown or malformed.
class _DetailNotFound extends StatelessWidget {
  const _DetailNotFound({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: kSpace16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: kSpace16),
            FilledButton.tonal(
              key: const Key('plan_not_found_back'),
              onPressed: () => context.pop(),
              child: const Text('Back'),
            ),
          ],
        ),
      ),
    );
  }
}