import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tokens.dart';
import '../../domain/plan.dart';
import '../../domain/subject.dart';
import '../providers/library_providers.dart';
import '../providers/plan_subject_edit_controller.dart';
import 'color_swatch_picker.dart';

/// Opens the Add / Edit plan or subject sheet.
///
/// The sheet is decided by what the caller passes:
///  * [plan]            → Edit that plan
///  * [subject]         → Edit that subject
///  * [subjectId] only  → load that subject and edit it
///  * [planId] only     → Add a subject inside that plan
///  * nothing           → Add a plan
///
/// Returns the saved [Plan] or [Subject] when the user saves, and `null` when
/// the sheet is dismissed, deleted or archived.
Future<Object?> showPlanSubjectEditSheet(
  BuildContext context,
  String? planId, {
  String? subjectId,
  Plan? plan,
  Subject? subject,
}) async {
  final container = ProviderScope.containerOf(context);

  var mode = EditMode.planCreate;
  Plan? existingPlan = plan;
  Subject? existingSubject = subject;
  String? initialParentPlanId;

  if (existingPlan != null) {
    mode = EditMode.planEdit;
  } else if (existingSubject != null) {
    mode = EditMode.subjectEdit;
  } else if (subjectId != null) {
    existingSubject = await container
        .read(subjectRepositoryProvider)
        .getSubject(subjectId);
    if (existingSubject == null) return null;
    mode = EditMode.subjectEdit;
  } else if (planId != null) {
    mode = EditMode.subjectCreate;
    initialParentPlanId = planId;
  }

  final isSubjectMode =
      mode == EditMode.subjectCreate || mode == EditMode.subjectEdit;
  if (!context.mounted) return null;

  // The parent-plan dropdown needs the non-archived plans. They are read here,
  // outside the widget tree, so the sheet itself never awaits anything.
  final planOptions = isSubjectMode
      ? await loadPlanOptions(container.read(planRepositoryProvider))
      : const <Plan>[];

  if (!context.mounted) return null;

  return showModalBottomSheet<Object?>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) => _PlanSubjectEditSheet(
      mode: mode,
      planOptions: planOptions,
      existingPlan: existingPlan,
      existingSubject: existingSubject,
      initialParentPlanId: initialParentPlanId,
    ),
  );
}

/// The sheet content. Holds no business logic: it reads
/// [PlanSubjectEditController] state and calls its methods.
class _PlanSubjectEditSheet extends ConsumerStatefulWidget {
  const _PlanSubjectEditSheet({
    required this.mode,
    required this.planOptions,
    this.existingPlan,
    this.existingSubject,
    this.initialParentPlanId,
  });

  final EditMode mode;

  /// Non-archived plans offered as a subject's parent. Empty in plan mode.
  final List<Plan> planOptions;
  final Plan? existingPlan;
  final Subject? existingSubject;
  final String? initialParentPlanId;

  @override
  ConsumerState<_PlanSubjectEditSheet> createState() =>
      _PlanSubjectEditSheetState();
}

class _PlanSubjectEditSheetState extends ConsumerState<_PlanSubjectEditSheet> {
  late final PlanSubjectEditController _controller;
  late final TextEditingController _nameController;
  late final VoidCallback _removeControllerListener;

  bool get _isPlanMode =>
      widget.mode == EditMode.planCreate || widget.mode == EditMode.planEdit;

  bool get _isEditMode =>
      widget.mode == EditMode.planEdit || widget.mode == EditMode.subjectEdit;

  @override
  void initState() {
    super.initState();
    _controller = PlanSubjectEditController(
      mode: widget.mode,
      planRepository: ref.read(planRepositoryProvider),
      subjectRepository: ref.read(subjectRepositoryProvider),
      existingPlan: widget.existingPlan,
      existingSubject: widget.existingSubject,
      initialParentPlanId: widget.initialParentPlanId,
    );
    _nameController = TextEditingController(
      text: _controller.currentState.name,
    );
    _removeControllerListener = _controller.addListener((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _removeControllerListener();
    _nameController.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Saves and closes with the saved entity on success.
  Future<void> _handleSave() async {
    final result = await _controller.save();
    if (!mounted) return;
    if (result.success) {
      Navigator.of(context).pop(result.entity);
    }
  }

  /// Archives or unarchives, then closes on success.
  Future<void> _handleArchive() async {
    final result = await _controller.toggleArchive();
    if (!mounted) return;
    if (result.success) {
      Navigator.of(context).pop();
    }
  }

  /// Confirms, deletes, and offers Archive when the item has study logs.
  Future<void> _handleDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('confirm_delete_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await _controller.delete();
    if (!mounted) return;

    if (result.success) {
      Navigator.of(context).pop();
      return;
    }

    if (!result.offerArchiveInstead) return;

    final archive = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(result.errorMessage ?? ''),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('archive_instead_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Archive instead'),
          ),
        ],
      ),
    );
    if (archive != true || !mounted) return;

    final archiveResult = await _controller.toggleArchive();
    if (!mounted) return;
    if (archiveResult.success) {
      Navigator.of(context).pop();
    }
  }

  String get _title => switch (widget.mode) {
    EditMode.planCreate => 'Add plan',
    EditMode.planEdit => 'Edit plan',
    EditMode.subjectCreate => 'Add subject',
    EditMode.subjectEdit => 'Edit subject',
  };

  /// The selected swatch. A new plan defaults to the first swatch (Indigo),
  /// so that default is shown selected instead of an empty palette.
  Color? get _selectedColor {
    if (_controller.currentState.color != null) {
      return Color(_controller.currentState.color!);
    }
    return _isPlanMode ? kSubjectIndigo : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shape = theme.bottomSheetTheme.shape;
    final borderRadius = shape is RoundedRectangleBorder
        ? shape.borderRadius
        : const BorderRadius.vertical(top: Radius.circular(kRadiusBottomSheet));

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        key: const Key('edit_sheet_surface'),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: borderRadius,
        ),
        child: SafeArea(
          top: false,
          child: Builder(
            builder: (context) {
              final state = _controller.currentState;
              return SingleChildScrollView(
                key: const Key('edit_sheet_scroll'),
                padding: const EdgeInsets.fromLTRB(
                  kScreenPaddingH,
                  0,
                  kScreenPaddingH,
                  kSpace24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(context, state),
                    const SizedBox(height: kSpace16),
                    _buildNameField(state),
                    const SizedBox(height: kSpace16),
                    ColorSwatchPicker(
                      selectedColor: _selectedColor,
                      onChange: (color) => _isPlanMode
                          ? _controller.setColor(color.toARGB32())
                          : _controller.setColorForSubject(color.toARGB32()),
                      allowUsePlanColor: !_isPlanMode,
                      onUsePlanColor: _isPlanMode
                          ? null
                          : _controller.useParentColor,
                    ),
                    if (!_isPlanMode) ...[
                      const SizedBox(height: kSpace24),
                      _buildParentPlanField(state),
                    ],
                    const SizedBox(height: kSpace24),
                    _buildActions(context, state),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, PlanSubjectEditState state) {
    final theme = Theme.of(context);
    final canDelete = _isEditMode && !state.isDefaultPlan;

    return Row(
      children: [
        Expanded(child: Text(_title, style: theme.textTheme.titleMedium)),
        if (canDelete)
          SizedBox(
            width: kMinTouchTarget,
            height: kMinTouchTarget,
            child: PopupMenuButton<String>(
              key: const Key('overflow_menu'),
              tooltip: 'More',
              icon: const Icon(Icons.more_vert),
              onSelected: (value) {
                if (value == 'delete') {
                  _handleDelete();
                }
              },
              itemBuilder: (menuContext) => const [
                PopupMenuItem<String>(
                  key: Key('delete_menu_item'),
                  value: 'delete',
                  child: Text('Delete'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildNameField(PlanSubjectEditState state) {
    return TextField(
      key: const Key('name_field'),
      controller: _nameController,
      enabled: !state.isSaving,
      textInputAction: TextInputAction.done,
      onChanged: _controller.setName,
      decoration: InputDecoration(
        labelText: 'Name',
        errorText: state.nameError,
      ),
    );
  }

  /// The parent-plan dropdown (subject mode only).
  ///
  /// Only non-archived plans are offered: the helper loads them before the
  /// sheet opens, so there is never a loading state here.
  Widget _buildParentPlanField(PlanSubjectEditState state) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Plan', style: theme.textTheme.labelLarge),
        const SizedBox(height: kSpace8),
        DropdownButtonFormField<String>(
          key: const Key('parent_plan_dropdown'),
          initialValue: state.parentPlanId,
          isExpanded: true,
          decoration: const InputDecoration(hintText: 'Select a plan'),
          items: [
            for (final plan in widget.planOptions)
              DropdownMenuItem<String>(
                key: Key('parent_plan_option_${plan.id}'),
                value: plan.id,
                child: Text(plan.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: state.isSaving
              ? null
              : (value) {
                  if (value != null) _controller.setParentPlan(value);
                },
        ),
      ],
    );
  }

  Widget _buildActions(BuildContext context, PlanSubjectEditState state) {
    final canArchive = _isEditMode && !state.isDefaultPlan;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: const Key('save_button'),
          onPressed: state.isSaving ? null : _handleSave,
          child: state.isSaving
              ? const SizedBox(
                  key: Key('save_progress'),
                  width: kSpace16,
                  height: kSpace16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
        if (state.generalError != null) ...[
          const SizedBox(height: kSpace8),
          Text(
            state.generalError!,
            key: const Key('general_error_text'),
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (canArchive) ...[
          const SizedBox(height: kSpace8),
          OutlinedButton(
            key: const Key('archive_button'),
            onPressed: state.isSaving ? null : _handleArchive,
            child: Text(state.isArchived ? 'Unarchive' : 'Archive'),
          ),
        ],
      ],
    );
  }
}
