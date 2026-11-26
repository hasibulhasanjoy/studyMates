import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../dashboard/presentation/entity_total_display.dart';
import '../../dashboard/presentation/providers/entity_totals_providers.dart';
import '../domain/plan.dart';
import '../domain/subject.dart';
import '../domain/subject_color.dart';
import 'plan_delete_flow.dart';
import 'plan_error_messages.dart';
import 'plan_subject_edit_sheet.dart';
import 'providers/library_providers.dart';
import 'providers/plan_detail_providers.dart';
import 'providers/plan_subject_edit_controller.dart';
import 'widgets/move_subject_sheet.dart';
import 'widgets/recent_sessions_section.dart';

/// Subject Detail: total, recent sessions, the color and the breadcrumb
/// (UI spec §5.10).
///
/// Watches the subject and its parent plan by id, so renames, color changes and
/// archive changes update live. Edit, archive and delete live in the app bar.
class SubjectDetailScreen extends ConsumerStatefulWidget {
  const SubjectDetailScreen({
    super.key,
    required this.planId,
    required this.subjectId,
  });

  final String planId;
  final String subjectId;

  @override
  ConsumerState<SubjectDetailScreen> createState() =>
      _SubjectDetailScreenState();
}

class _SubjectDetailScreenState extends ConsumerState<SubjectDetailScreen> {
  bool _hasSeenSubject = false;

  @override
  Widget build(BuildContext context) {
    final subjectAsync = ref.watch(subjectByIdProvider(widget.subjectId));

    return subjectAsync.when(
      loading: () => _DetailScaffold(
        body: const _DetailLoading(key: Key('subject_detail_loading')),
      ),
      error: (error, stackTrace) => _DetailScaffold(
        body: const _DetailError(
          key: Key('subject_detail_error'),
          message: 'Something went wrong while loading this subject.',
        ),
      ),
      data: (subject) {
        if (subject == null) {
          if (_hasSeenSubject) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && context.canPop()) {
                context.pop();
              }
            });
            return const Scaffold(body: SizedBox.shrink());
          }
          return _DetailScaffold(
            body: _DetailNotFound(
              key: const Key('subject_detail_not_found'),
              message: 'Subject not found.',
            ),
          );
        }
        _hasSeenSubject = true;

        final planAsync = ref.watch(planByIdProvider(subject.planId));

        return planAsync.when(
          loading: () => _DetailScaffold(
            body: const _DetailLoading(key: Key('subject_detail_plan_loading')),
          ),
          error: (error, stackTrace) => _DetailScaffold(
            body: const _DetailError(
              key: Key('subject_detail_plan_error'),
              message: 'Something went wrong while loading the plan.',
            ),
          ),
          data: (plan) {
            if (plan == null) {
              if (_hasSeenSubject) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && context.canPop()) {
                    context.pop();
                  }
                });
                return const Scaffold(body: SizedBox.shrink());
              }
              return _DetailScaffold(
                body: _DetailNotFound(
                  key: const Key('subject_detail_plan_not_found'),
                  message: 'Plan not found.',
                ),
              );
            }

            return Scaffold(
              appBar: _buildAppBar(context, subject),
              body: _SubjectDetailBody(plan: plan, subject: subject),
            );
          },
        );
      },
    );
  }

  Future<void> _openEditSubject(Subject subject) async {
    await showPlanSubjectEditSheet(context, null, subject: subject);
  }

  Future<void> _openMoveSubject(Subject subject) async {
    await showMoveSubjectSheet(context, subject);
  }

  Future<void> _toggleArchive(Subject subject) async {
    try {
      await ref
          .read(subjectRepositoryProvider)
          .setSubjectArchived(subject.id, archived: !subject.isArchived);
    } catch (error) {
      if (!mounted) return;
      _showMessage(planErrorMessage(error));
    }
  }

  Future<void> _deleteSubject(Subject subject) async {
    final controller = PlanSubjectEditController(
      mode: EditMode.subjectEdit,
      planRepository: ref.read(planRepositoryProvider),
      subjectRepository: ref.read(subjectRepositoryProvider),
      existingSubject: subject,
    );

    final outcome = await showDeleteWithArchiveFallback(
      context: context,
      delete: controller.delete,
      archive: () async {
        try {
          await ref
              .read(subjectRepositoryProvider)
              .setSubjectArchived(subject.id, archived: true);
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
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, Subject subject) {
    final theme = Theme.of(context);

    return AppBar(
      title: Text(
        subject.name,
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
          key: const Key('subject_edit_action'),
          tooltip: 'Edit subject',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => _openEditSubject(subject),
        ),
        SizedBox(
          width: kMinTouchTarget,
          height: kMinTouchTarget,
          child: PopupMenuButton<_SubjectMenuAction>(
            key: const Key('subject_overflow_menu'),
            tooltip: 'More',
            icon: const Icon(Icons.more_vert),
            onSelected: (action) {
              switch (action) {
                case _SubjectMenuAction.archive:
                  _toggleArchive(subject);
                case _SubjectMenuAction.move:
                  _openMoveSubject(subject);
                case _SubjectMenuAction.delete:
                  _deleteSubject(subject);
              }
            },
            itemBuilder: (menuContext) => [
              PopupMenuItem<_SubjectMenuAction>(
                key: const Key('subject_archive_menu_item'),
                value: _SubjectMenuAction.archive,
                child: Text(subject.isArchived ? 'Unarchive' : 'Archive'),
              ),
              PopupMenuItem<_SubjectMenuAction>(
                key: const Key('subject_move_menu_item'),
                value: _SubjectMenuAction.move,
                child: const Text('Move to another plan'),
              ),
              PopupMenuItem<_SubjectMenuAction>(
                key: const Key('subject_delete_menu_item'),
                value: _SubjectMenuAction.delete,
                child: const Text('Delete subject'),
              ),
            ],
          ),
        ),
        const SizedBox(width: kSpace8),
      ],
    );
  }
}

/// The Subject Detail overflow menu actions.
enum _SubjectMenuAction { archive, move, delete }

/// The loaded subject body: the header card and the recent sessions list.
class _SubjectDetailBody extends StatelessWidget {
  const _SubjectDetailBody({required this.plan, required this.subject});

  final Plan plan;
  final Subject subject;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const Key('subject_detail_list'),
      padding: const EdgeInsets.fromLTRB(
        kScreenPaddingH,
        kSpace16,
        kScreenPaddingH,
        kSpace32,
      ),
      children: [
        _SubjectHeader(plan: plan, subject: subject),
        const SizedBox(height: kSpace24),
        RecentSessionsSection(subjectId: subject.id),
      ],
    );
  }
}

/// The Subject Detail header: display color dot, `Plan › Subject` breadcrumb,
/// the archived label and the subject's lifetime total from the stats
/// providers.
class _SubjectHeader extends ConsumerWidget {
  const _SubjectHeader({required this.plan, required this.subject});

  final Plan plan;
  final Subject subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final displayColor = subjectDisplayColor(plan.color, subject.color);
    final AsyncValue<int> total = ref.watch(subjectTotalMsProvider(subject.id));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Row(
          children: [
            Container(
              key: const Key('subject_detail_color_dot'),
              width: kSpace12,
              height: kSpace12,
              decoration: BoxDecoration(
                color: Color(displayColor),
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
                    '${plan.name} › ${subject.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (subject.isArchived) ...[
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
              key: const Key('subject_total_value'),
              style: theme.textTheme.headlineSmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Scaffold used while the subject or its plan is loading or failed.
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

/// Centered progress indicator for the subject and plan streams.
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
            Icon(Icons.search_off, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: kSpace16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: kSpace16),
            FilledButton.tonal(
              key: const Key('detail_not_found_back'),
              onPressed: () => context.pop(),
              child: const Text('Back'),
            ),
          ],
        ),
      ),
    );
  }
}
