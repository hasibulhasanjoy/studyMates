import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/time/duration_format.dart';
import '../../../core/theme/tokens.dart';
import '../domain/plan.dart';
import '../domain/subject.dart';
import '../domain/subject_color.dart';
import 'providers/plan_detail_providers.dart';
import 'widgets/recent_sessions_section.dart';

/// Subject Detail: total, recent sessions, the color and the breadcrumb
/// (UI spec §5.10).
///
/// Watches the subject and its parent plan by id, so renames, color changes and
/// archive changes update live. Actions arrive in a later step.
class SubjectDetailScreen extends ConsumerWidget {
  const SubjectDetailScreen({
    super.key,
    required this.planId,
    required this.subjectId,
  });

  final String planId;
  final String subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjectAsync = ref.watch(subjectByIdProvider(subjectId));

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
          return const Scaffold(body: SizedBox.shrink());
        }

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
              return const Scaffold(body: SizedBox.shrink());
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
    );
  }
}

/// The loaded subject body: the header card and the recent sessions placeholder.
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
        const RecentSessionsSection(),
      ],
    );
  }
}

/// The Subject Detail header: display color dot, `Plan › Subject` breadcrumb,
/// the archived label and the placeholder total.
class _SubjectHeader extends StatelessWidget {
  const _SubjectHeader({required this.plan, required this.subject});

  final Plan plan;
  final Subject subject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayColor = subjectDisplayColor(plan.color, subject.color);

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
              formatDurationShort(Duration.zero),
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