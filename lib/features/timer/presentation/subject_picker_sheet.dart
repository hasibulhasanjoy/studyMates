import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../dashboard/presentation/entity_total_display.dart';
import '../../dashboard/presentation/providers/entity_totals_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/empty_state_copy.dart';
import '../../plans/domain/plan.dart';
import '../../plans/domain/subject.dart';
import '../../plans/domain/subject_color.dart';
import '../domain/subject_picker_logic.dart';
import '../domain/subject_selection.dart';
import 'subject_picker_providers.dart';

/// The separator between a plan and a subject in labels (`Plan › Subject`).
const String _breadcrumb = '\u203A';

/// Opens the Subject Picker bottom sheet and returns the chosen
/// [SubjectSelection], or `null` when the sheet is dismissed (no change).
///
/// This is the single entry point T-14 calls:
/// ```dart
/// final selection = await showSubjectPicker(context, current: current);
/// ```
///
/// [current] is the pair to highlight; when it is null the sheet highlights the
/// resolved last-used pair ([initialSubjectSelectionProvider]).
Future<SubjectSelection?> showSubjectPicker(
  BuildContext context, {
  SubjectSelection? current,
}) {
  return showModalBottomSheet<SubjectSelection>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _SubjectPickerSheet(current: current),
  );
}

/// The picker content. Holds only local UI state (the query and which plan
/// groups are collapsed) and calls the pure logic in
/// `subject_picker_logic.dart` for every decision.
class _SubjectPickerSheet extends ConsumerStatefulWidget {
  const _SubjectPickerSheet({this.current});

  final SubjectSelection? current;

  @override
  ConsumerState<_SubjectPickerSheet> createState() =>
      _SubjectPickerSheetState();
}

class _SubjectPickerSheetState extends ConsumerState<_SubjectPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _collapsedPlanIds = <String>{};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String get _query => _searchController.text.trim();

  void _onQueryChanged(String _) => setState(() {});

  void _clearQuery() {
    _searchController.clear();
    setState(() {});
  }

  void _toggleCollapsed(String planId) {
    setState(() {
      if (!_collapsedPlanIds.add(planId)) {
        _collapsedPlanIds.remove(planId);
      }
    });
  }

  void _select(SubjectSelection selection) {
    Navigator.of(context).pop(selection);
  }

  Future<void> _createSubject(String planId) async {
    final flow = ref.read(createSubjectFlowProvider);
    final selection = await flow(context, initialPlanId: planId);
    if (!mounted) return;
    if (selection != null) {
      Navigator.of(context).pop(selection);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(subjectPickerDataProvider);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.sizeOf(context).height * kSheetMaxHeightFraction,
        ),
        child: switch (dataAsync) {
          AsyncData(:final value) => _buildContent(context, value),
          AsyncError() => _buildError(context),
          _ => _buildLoading(context),
        },
      ),
    );
  }

  Widget _buildLoading(BuildContext context) {
    return const AppLoading();
  }

  Widget _buildError(BuildContext context) {
    return AppErrorState(
      key: const Key('picker_error'),
      compact: true,
      onRetry: () {
        ref.invalidate(pickerPlansProvider);
        ref.invalidate(pickerSubjectsProvider);
        ref.invalidate(pickerRecentPairsProvider);
      },
    );
  }

  Widget _buildContent(BuildContext context, SubjectPickerData data) {
    final theme = Theme.of(context);
    final initialSelection = ref.watch(initialSubjectSelectionProvider);
    final effectiveSelection = widget.current ?? initialSelection;
    final groups = buildPickerGroups(
      plans: data.plans,
      subjects: data.subjects,
      query: _searchController.text,
    );
    final searching = _query.isNotEmpty;
    final showNoMatches = searching && groups.isEmpty;
    final showGlobalEmpty = data.subjects.isEmpty;
    final showEmptyState = showNoMatches || showGlobalEmpty;
    final defaultPlanId = _defaultPlanId(data, effectiveSelection);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
          child: Text('Choose subject', style: theme.textTheme.titleMedium),
        ),
        const SizedBox(height: kSpace12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
          child: _buildSearchField(context),
        ),
        if (data.recentSelections.isNotEmpty) ...[
          const SizedBox(height: kSpace16),
          _buildRecentRow(context, data, effectiveSelection),
        ],
        const SizedBox(height: kSpace16),
        Flexible(
          child: showNoMatches
              ? _buildNoMatches(context, defaultPlanId)
              : ListView(
                  key: const Key('picker_list'),
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: kScreenPaddingH,
                  ),
                  children: [
                    if (showGlobalEmpty)
                      _buildGlobalEmpty(context, defaultPlanId),
                    for (final group in groups)
                      ..._buildGroup(
                        context,
                        data,
                        group,
                        effectiveSelection,
                        searching: searching,
                      ),
                  ],
                ),
        ),
        if (!showEmptyState) ...[
          const SizedBox(height: kSpace12),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kScreenPaddingH,
              0,
              kScreenPaddingH,
              kSpace12,
            ),
            child: _buildNewSubjectButton(context, data, effectiveSelection),
          ),
        ],
      ],
    );
  }

  Widget _buildSearchField(BuildContext context) {
    return TextField(
      key: const Key('picker_search_field'),
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: _onQueryChanged,
      decoration: InputDecoration(
        hintText: 'Search subjects',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                key: const Key('picker_search_clear'),
                tooltip: 'Clear',
                icon: const Icon(Icons.close),
                onPressed: _clearQuery,
              ),
      ),
    );
  }

  Widget _buildRecentRow(
    BuildContext context,
    SubjectPickerData data,
    SubjectSelection? effectiveSelection,
  ) {
    final theme = Theme.of(context);
    final bool isLight = theme.brightness == Brightness.light;
    final AppColors appColors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
          child: Text('Recent', style: theme.textTheme.labelLarge),
        ),
        const SizedBox(height: kSpace8),
        SizedBox(
          height: kMinTouchTarget,
          child: ListView.separated(
            key: const Key('picker_recent_list'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
            itemCount: data.recentSelections.length,
            separatorBuilder: (_, __) => const SizedBox(width: kSpace8),
            itemBuilder: (context, index) {
              final selection = data.recentSelections[index];
              final Key chipKey = Key('picker_recent_chip_$index');
              final Widget dot = _buildDot(
                _recentDotColor(data, selection),
                // The light chip uses the new radius; dark keeps its existing
                // 12 dp dot so its rendering is unchanged.
                diameter: isLight ? kRecentChipDotRadius * 2 : kSpace12,
              );
              final Widget label = Text(
                _recentLabel(data, selection),
                overflow: TextOverflow.ellipsis,
              );
              if (!isLight) {
                return ChoiceChip(
                  key: chipKey,
                  avatar: dot,
                  label: label,
                  selected: selection == effectiveSelection,
                  showCheckmark: false,
                  onSelected: (_) => _select(selection),
                );
              }
              return ActionChip(
                key: chipKey,
                avatar: dot,
                label: label,
                color: WidgetStateProperty.resolveWith((
                  Set<WidgetState> states,
                ) {
                  if (states.contains(WidgetState.pressed)) {
                    return kLightChipTonalPressed;
                  }
                  return appColors.chipTonalFill;
                }),
                side: BorderSide(
                  color: appColors.chipTonalLabel.withValues(alpha: 0.25),
                ),
                labelStyle: theme.chipTheme.labelStyle?.copyWith(
                  color: appColors.chipTonalLabel,
                ),
                onPressed: () => _select(selection),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNoMatches(BuildContext context, String? planId) {
    return AppEmptyState(
      key: const Key('picker_no_matches'),
      icon: Icons.search_off,
      message: EmptyStateCopy.pickerNoMatch(_query),
      actionLabel: planId == null ? null : EmptyStateCopy.newSubject,
      onAction: planId == null ? null : () => _createSubject(planId),
      compact: true,
      bottomInset: 0,
    );
  }

  Widget _buildGlobalEmpty(BuildContext context, String? planId) {
    return AppEmptyState(
      key: const Key('picker_no_subjects'),
      icon: Icons.label_outline,
      message: EmptyStateCopy.pickerNoSubjects,
      actionLabel: planId == null ? null : EmptyStateCopy.newSubject,
      onAction: planId == null ? null : () => _createSubject(planId),
      compact: true,
      bottomInset: 0,
    );
  }

  /// The plan that a `New subject` action should open, preferring the current
  /// or resolved pair and otherwise the first visible plan.
  String? _defaultPlanId(
    SubjectPickerData data,
    SubjectSelection? effectiveSelection,
  ) {
    final preferred = widget.current?.planId ?? effectiveSelection?.planId;
    if (preferred != null && data.plans.any((plan) => plan.id == preferred)) {
      return preferred;
    }
    return data.plans.isEmpty ? null : data.plans.first.id;
  }

  /// The header plus its (animated) rows. The header is always shown; the rows
  /// are collapsed when the user tapped the header, unless a search is active.
  List<Widget> _buildGroup(
    BuildContext context,
    SubjectPickerData data,
    PickerPlanGroup group,
    SubjectSelection? effectiveSelection, {
    required bool searching,
  }) {
    final expanded = searching || !_collapsedPlanIds.contains(group.plan.id);

    return [
      _buildPlanHeader(context, group, expanded: expanded),
      AnimatedSize(
        duration: kDurationFast,
        curve: kCurveDefault,
        alignment: Alignment.topCenter,
        child: expanded
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (group.subjects.isEmpty && data.subjects.isNotEmpty)
                    Padding(
                      key: Key('picker_plan_no_subjects_${group.plan.id}'),
                      padding: const EdgeInsets.fromLTRB(
                        kSpace12,
                        0,
                        kSpace12,
                        kSpace8,
                      ),
                      child: Text(
                        EmptyStateCopy.pickerPlanNoSubjects,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (group.showNoSubjectRow)
                    _buildSelectionRow(
                      context,
                      rowKey: 'picker_no_subject_row_${group.plan.id}',
                      dotColor: Color(group.plan.color),
                      label: 'No subject',
                      selected:
                          effectiveSelection ==
                          SubjectSelection(planId: group.plan.id),
                      onTap: () =>
                          _select(SubjectSelection(planId: group.plan.id)),
                    ),
                  for (final subject in group.subjects)
                    _buildSelectionRow(
                      context,
                      rowKey: 'picker_subject_row_${subject.id}',
                      dotColor: Color(
                        subjectDisplayColor(group.plan.color, subject.color),
                      ),
                      label: subject.name,
                      selected:
                          effectiveSelection ==
                          SubjectSelection(
                            planId: group.plan.id,
                            subjectId: subject.id,
                          ),
                      onTap: () => _select(
                        SubjectSelection(
                          planId: group.plan.id,
                          subjectId: subject.id,
                        ),
                      ),
                    ),
                ],
              )
            : const SizedBox(width: double.infinity),
      ),
    ];
  }

  Widget _buildPlanHeader(
    BuildContext context,
    PickerPlanGroup group, {
    required bool expanded,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      key: Key('picker_plan_header_${group.plan.id}'),
      onTap: () => _toggleCollapsed(group.plan.id),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kMinTouchTarget),
        child: Row(
          children: [
            _buildDot(Color(group.plan.color)),
            const SizedBox(width: kSpace12),
            Expanded(
              child: Text(
                group.plan.name,
                style: theme.textTheme.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: kSpace8),
            _PlanTotalLabel(planId: group.plan.id),
            const SizedBox(width: kSpace4),
            AnimatedRotation(
              turns: expanded ? 0 : -0.25,
              duration: kDurationFast,
              curve: kCurveDefault,
              child: const Icon(Icons.expand_more),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionRow(
    BuildContext context, {
    required String rowKey,
    required Color dotColor,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: Key(rowKey),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinTouchTarget),
          child: Row(
            children: [
              const SizedBox(width: kSpace12),
              _buildDot(dotColor),
              const SizedBox(width: kSpace12),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (selected)
                Icon(
                  Icons.check,
                  key: Key('${rowKey}_check'),
                  color: theme.colorScheme.primary,
                ),
              const SizedBox(width: kSpace4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNewSubjectButton(
    BuildContext context,
    SubjectPickerData data,
    SubjectSelection? effectiveSelection,
  ) {
    final planId = widget.current?.planId ?? effectiveSelection?.planId;
    return SizedBox(
      height: kMinTouchTarget,
      child: OutlinedButton.icon(
        key: const Key('picker_new_subject_button'),
        onPressed: planId == null ? null : () => _createSubject(planId),
        icon: const Icon(Icons.add),
        label: const Text('New subject'),
      ),
    );
  }

  Widget _buildDot(Color color, {double diameter = kSpace12}) {
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  String _recentLabel(SubjectPickerData data, SubjectSelection selection) {
    final plan = _planById(data.plans, selection.planId);
    final planName = plan?.name ?? '';
    final subjectId = selection.subjectId;
    if (subjectId == null) return planName;
    final subject = _subjectById(data.subjects, subjectId);
    return subject == null
        ? planName
        : '$planName $_breadcrumb ${subject.name}';
  }

  Color _recentDotColor(SubjectPickerData data, SubjectSelection selection) {
    final plan = _planById(data.plans, selection.planId);
    final planColor = plan?.color;
    final subjectId = selection.subjectId;
    if (subjectId == null) {
      return planColor == null ? kSubjectIndigo : Color(planColor);
    }
    final subject = _subjectById(data.subjects, subjectId);
    return Color(subjectDisplayColor(planColor, subject?.color));
  }

  Plan? _planById(List<Plan> plans, String id) {
    for (final plan in plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }

  Subject? _subjectById(List<Subject> subjects, String id) {
    for (final subject in subjects) {
      if (subject.id == id) return subject;
    }
    return null;
  }
}

/// The plan's lifetime total beside its header in the picker.
///
/// Reads the same StatsCalculator-backed family as the Library cards, so a
/// picker header and the matching card can never disagree.
class _PlanTotalLabel extends ConsumerWidget {
  const _PlanTotalLabel({required this.planId});

  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Text(
      formatTotalMs(ref.watch(planTotalMsProvider(planId))),
      key: Key('picker_plan_total_$planId'),
      style: theme.textTheme.labelLarge?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
