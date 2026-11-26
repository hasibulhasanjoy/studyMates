import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../features/plans/domain/plan.dart';
import '../../../features/plans/domain/subject.dart';
import '../../../features/plans/domain/subject_color.dart';
import 'resolved_filter_provider.dart';

/// What the user picked in a filter sheet.
sealed class FilterScopeChoice {
  const FilterScopeChoice();
}

/// Clear the scope: "All plans" / "All subjects".
final class ClearScopeChoice extends FilterScopeChoice {
  /// Creates a clear-scope choice.
  const ClearScopeChoice();

  @override
  bool operator ==(Object other) => other is ClearScopeChoice;

  @override
  int get hashCode => (ClearScopeChoice).hashCode;

  @override
  String toString() => 'ClearScopeChoice()';
}

/// Filter by one plan, which includes every subject in it.
final class PlanScopeChoice extends FilterScopeChoice {
  /// Creates a plan choice.
  const PlanScopeChoice(this.planId);

  /// The selected plan id.
  final String planId;

  @override
  bool operator ==(Object other) {
    return other is PlanScopeChoice && other.planId == planId;
  }

  @override
  int get hashCode => Object.hash(PlanScopeChoice, planId);

  @override
  String toString() => 'PlanScopeChoice($planId)';
}

/// Filter by one subject; its plan is derived for display (decision D4).
final class SubjectScopeChoice extends FilterScopeChoice {
  /// Creates a subject choice.
  const SubjectScopeChoice({required this.planId, required this.subjectId});

  /// The subject's plan id.
  final String planId;

  /// The selected subject id.
  final String subjectId;

  @override
  bool operator ==(Object other) {
    return other is SubjectScopeChoice &&
        other.planId == planId &&
        other.subjectId == subjectId;
  }

  @override
  int get hashCode => Object.hash(SubjectScopeChoice, planId, subjectId);

  @override
  String toString() => 'SubjectScopeChoice($planId, $subjectId)';
}

/// Opens the plan filter sheet; returns the choice or null when dismissed.
Future<FilterScopeChoice?> showPlanFilterSheet(
  BuildContext context, {
  String? selectedPlanId,
}) {
  return showModalBottomSheet<FilterScopeChoice>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(kRadiusBottomSheet),
      ),
    ),
    builder: (BuildContext context) =>
        PlanFilterSheet(selectedPlanId: selectedPlanId),
  );
}

/// Opens the subject filter sheet; returns the choice or null when dismissed.
Future<FilterScopeChoice?> showSubjectFilterSheet(
  BuildContext context, {
  String? selectedPlanId,
  String? selectedSubjectId,
}) {
  return showModalBottomSheet<FilterScopeChoice>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(kRadiusBottomSheet),
      ),
    ),
    builder: (BuildContext context) => SubjectFilterSheet(
      selectedPlanId: selectedPlanId,
      selectedSubjectId: selectedSubjectId,
    ),
  );
}

/// The plan filter sheet: All plans, then every plan by name.
class PlanFilterSheet extends ConsumerWidget {
  /// Creates the sheet; [selectedPlanId] is highlighted when present.
  const PlanFilterSheet({super.key, this.selectedPlanId});

  /// The plan to check, or null when the scope is not a plan.
  final String? selectedPlanId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Plan>> options = ref.watch(planOptionsProvider);
    return switch (options) {
      AsyncData(:final List<Plan> value) => _buildList(context, value),
      AsyncError() => const _SheetMessage(
        messageKey: Key('filter_sheet_error'),
        message: "We couldn't load your plans. Please try again.",
      ),
      _ => const _SheetLoading(),
    };
  }

  Widget _buildList(BuildContext context, List<Plan> plans) {
    return _SheetFrame(
      title: 'Filter by plan',
      child: plans.isEmpty
          ? const _SheetMessage(
              messageKey: Key('filter_plan_empty'),
              message: 'No plans yet.',
            )
          : ListView(
              key: const Key('filter_plan_list'),
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(
                horizontal: kScreenPaddingH,
              ),
              children: [
                _ScopeRow(
                  key: const Key('filter_plan_all'),
                  label: 'All plans',
                  selected: selectedPlanId == null,
                  onTap: () => Navigator.of(
                    context,
                  ).pop(const ClearScopeChoice()),
                ),
                for (final Plan plan in plans)
                  _ScopeRow(
                    key: Key('filter_plan_${plan.id}'),
                    label: plan.name,
                    dotColor: Color(plan.color),
                    archived: plan.isArchived,
                    archivedKey: 'filter_plan_archived_${plan.id}',
                    selected: plan.id == selectedPlanId,
                    onTap: () => Navigator.of(
                      context,
                    ).pop(PlanScopeChoice(plan.id)),
                  ),
              ],
            ),
    );
  }
}

/// The subject filter sheet: All subjects, then subjects grouped by plan.
class SubjectFilterSheet extends ConsumerWidget {
  /// Creates the sheet; [selectedSubjectId] is highlighted when present.
  const SubjectFilterSheet({
    super.key,
    this.selectedPlanId,
    this.selectedSubjectId,
  });

  /// The subject's plan, used only for context.
  final String? selectedPlanId;

  /// The subject to check, or null when the scope is not a subject.
  final String? selectedSubjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<SubjectOptionGroup>> options = ref.watch(
      subjectOptionsProvider,
    );
    return switch (options) {
      AsyncData(:final List<SubjectOptionGroup> value) => _buildList(
        context,
        value,
      ),
      AsyncError() => const _SheetMessage(
        messageKey: Key('filter_sheet_error'),
        message: "We couldn't load your subjects. Please try again.",
      ),
      _ => const _SheetLoading(),
    };
  }

  Widget _buildList(BuildContext context, List<SubjectOptionGroup> groups) {
    final ThemeData theme = Theme.of(context);
    return _SheetFrame(
      title: 'Filter by subject',
      child: groups.isEmpty
          ? const _SheetMessage(
              messageKey: Key('filter_subject_empty'),
              message: 'No subjects yet.',
            )
          : ListView(
              key: const Key('filter_subject_list'),
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(
                horizontal: kScreenPaddingH,
              ),
              children: [
                _ScopeRow(
                  key: const Key('filter_subject_all'),
                  label: 'All subjects',
                  selected: selectedSubjectId == null,
                  onTap: () => Navigator.of(
                    context,
                  ).pop(const ClearScopeChoice()),
                ),
                for (final SubjectOptionGroup group in groups) ...[
                  _buildGroupHeader(context, theme, group),
                  if (group.subjects.isEmpty)
                    Padding(
                      key: Key('filter_subject_none_${group.plan.id}'),
                      padding: const EdgeInsets.only(
                        left: kSpace24,
                        top: kSpace8,
                        bottom: kSpace8,
                      ),
                      child: Text(
                        'No subjects yet.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else
                    for (final Subject subject in group.subjects)
                      _ScopeRow(
                        key: Key('filter_subject_${subject.id}'),
                        label: subject.name,
                        indent: true,
                        dotColor: Color(
                          subjectDisplayColor(
                            group.plan.color,
                            subject.color,
                          ),
                        ),
                        archived: subject.isArchived,
                        archivedKey:
                            'filter_subject_archived_${subject.id}',
                        selected: subject.id == selectedSubjectId,
                        onTap: () => Navigator.of(context).pop(
                          SubjectScopeChoice(
                            planId: group.plan.id,
                            subjectId: subject.id,
                          ),
                        ),
                      ),
                ],
              ],
            ),
    );
  }

  Widget _buildGroupHeader(
    BuildContext context,
    ThemeData theme,
    SubjectOptionGroup group,
  ) {
    return Padding(
      key: Key('filter_plan_header_${group.plan.id}'),
      padding: const EdgeInsets.only(top: kSpace16, bottom: kSpace4),
      child: Row(
        children: [
          _Dot(color: Color(group.plan.color)),
          const SizedBox(width: kSpace8),
          Expanded(
            child: Text(
              group.plan.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge,
            ),
          ),
          if (group.plan.isArchived)
            Padding(
              padding: const EdgeInsets.only(left: kSpace8),
              child: Text(
                'Archived',
                key: Key('filter_plan_archived_${group.plan.id}'),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Title, scrollable body and bottom padding shared by both sheets.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * kSheetMaxHeightFraction,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: kSpace12),
          Flexible(child: child),
          const SizedBox(height: kSpace12),
        ],
      ),
    );
  }
}

class _SheetLoading extends StatelessWidget {
  const _SheetLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      key: Key('filter_sheet_loading'),
      padding: EdgeInsets.all(kSpace32),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class _SheetMessage extends StatelessWidget {
  const _SheetMessage({required this.messageKey, required this.message});

  final Key messageKey;
  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(kSpace32),
      child: Center(
        child: Text(
          message,
          key: messageKey,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// One tappable row with an optional colour dot, archive marker and check.
class _ScopeRow extends StatelessWidget {
  const _ScopeRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dotColor,
    this.archived = false,
    this.archivedKey,
    this.indent = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;
  final bool archived;
  final String? archivedKey;
  final bool indent;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTouchTarget),
          child: Row(
            children: [
              if (indent) const SizedBox(width: kSpace24),
              if (dotColor != null) ...[
                _Dot(color: dotColor!),
                const SizedBox(width: kSpace12),
              ],
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              if (archived)
                Padding(
                  padding: const EdgeInsets.only(left: kSpace8),
                  child: Text(
                    'Archived',
                    key: archivedKey == null ? null : Key(archivedKey!),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (selected) ...[
                const SizedBox(width: kSpace8),
                Icon(Icons.check, color: theme.colorScheme.primary),
              ],
              const SizedBox(width: kSpace4),
            ],
          ),
        ),
      ),
    );
  }
}

/// The 12dp colour dot used by the pickers.
class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: kSpace12,
      height: kSpace12,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
