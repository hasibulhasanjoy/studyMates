import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tokens.dart';
import '../../domain/plan.dart';
import '../../domain/subject.dart';
import '../plan_error_messages.dart';
import '../providers/library_providers.dart';

/// Opens the Move Subject sheet: lists the non-archived plans a subject can be
/// moved to, then confirms the move (T-10 step 9).
///
/// Returns the target plan when the move succeeded, and `null` when the sheet
/// was dismissed or the move failed (a name conflict is shown inline and
/// nothing is changed).
Future<Plan?> showMoveSubjectSheet(
  BuildContext context,
  Subject subject,
) async {
  final container = ProviderScope.containerOf(context);

  // Only non-archived plans are offered; the current plan is never listed.
  final allPlans = await loadPlanOptions(container.read(planRepositoryProvider));
  final options = allPlans.where((plan) => plan.id != subject.planId).toList();

  if (!context.mounted) return null;

  return showModalBottomSheet<Plan>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (sheetContext) => _MoveSubjectSheet(
      subject: subject,
      plans: options,
    ),
  );
}

/// The Move Subject sheet content. Holds no business logic: it reads the
/// non-archived plans passed in and calls the subject repository.
class _MoveSubjectSheet extends ConsumerStatefulWidget {
  const _MoveSubjectSheet({required this.subject, required this.plans});

  /// The subject being moved.
  final Subject subject;

  /// Non-archived plans other than the subject's current one.
  final List<Plan> plans;

  @override
  ConsumerState<_MoveSubjectSheet> createState() => _MoveSubjectSheetState();
}

class _MoveSubjectSheetState extends ConsumerState<_MoveSubjectSheet> {
  /// The plan awaiting confirmation, or null while picking a target.
  Plan? _selected;

  bool _isMoving = false;
  String? _errorText;

  Future<void> _pickPlan(Plan plan) async {
    setState(() {
      _selected = plan;
      _errorText = null;
    });
  }

  Future<void> _confirmMove() async {
    final target = _selected;
    if (target == null) return;

    setState(() {
      _isMoving = true;
      _errorText = null;
    });

    try {
      await ref
          .read(subjectRepositoryProvider)
          .moveSubject(widget.subject.id, target.id);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isMoving = false;
        _errorText = planErrorMessage(error);
      });
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pop(target);
  }

  void _back() {
    setState(() {
      _selected = null;
      _errorText = null;
    });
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
      child: Material(
        key: const Key('move_subject_sheet_surface'),
        color: theme.colorScheme.surface,
        borderRadius: borderRadius,
        child: SafeArea(
          top: false,
          child: _selected == null
              ? _buildPlanList(theme)
              : _buildConfirm(theme, _selected!),
        ),
      ),
    );
  }

  Widget _buildPlanList(ThemeData theme) {
    return SingleChildScrollView(
      key: const Key('move_subject_sheet_scroll'),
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
          Text('Move to another plan', style: theme.textTheme.titleMedium),
          const SizedBox(height: kSpace16),
          if (widget.plans.isEmpty)
            Text(
              'No other plans to move to.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            for (final plan in widget.plans)
              ListTile(
                key: Key('move_plan_option_${plan.id}'),
                contentPadding: EdgeInsets.zero,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: _isMoving ? null : () => _pickPlan(plan),
              ),
        ],
      ),
    );
  }

  Widget _buildConfirm(ThemeData theme, Plan target) {
    return Padding(
      key: const Key('move_subject_confirm'),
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
          Text('Move to another plan', style: theme.textTheme.titleMedium),
          const SizedBox(height: kSpace16),
          Text(
            'Move "${widget.subject.name}" to "${target.name}"?',
            style: theme.textTheme.bodyMedium,
          ),
          if (_errorText != null) ...[
            const SizedBox(height: kSpace12),
            Text(
              _errorText!,
              key: const Key('move_subject_error'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: kSpace24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('move_subject_cancel'),
                  onPressed: _isMoving ? null : _back,
                  child: const Text('Back'),
                ),
              ),
              const SizedBox(width: kSpace12),
              Expanded(
                child: FilledButton(
                  key: const Key('move_subject_confirm_button'),
                  onPressed: _isMoving ? null : _confirmMove,
                  child: _isMoving
                      ? const SizedBox(
                          key: Key('move_subject_progress'),
                          width: kSpace16,
                          height: kSpace16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Move'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}