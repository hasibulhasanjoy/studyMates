import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/tokens.dart';
import '../domain/plan.dart';
import '../domain/subject.dart';
import 'providers/plan_detail_providers.dart';
import 'widgets/plan_total_header.dart';
import 'widgets/subject_list_tile.dart';
import 'widgets/subjects_empty_state.dart';

/// Plan Detail: total, subjects and the archived toggle (UI spec §5.10).
///
/// Watches the plan and its subjects by id, so renames, additions and archive
/// changes update live. Subject rows open Subject Detail. Actions arrive in
/// the next step.
class PlanDetailScreen extends ConsumerStatefulWidget {
  const PlanDetailScreen({super.key, required this.planId});

  final String planId;

  @override
  ConsumerState<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends ConsumerState<PlanDetailScreen> {
  bool _showArchived = false;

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
          return const Scaffold(body: SizedBox.shrink());
        }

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
            ),
          ),
        );
      },
    );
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
  });

  final Plan plan;
  final List<Subject> subjects;
  final bool showArchived;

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
          SubjectsEmptyState(onAddSubject: () {})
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