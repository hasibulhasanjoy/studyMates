import 'package:flutter/material.dart';

import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/empty_state_copy.dart';

/// The shared empty state shown in Plan Detail when a plan has no visible
/// subject.
///
/// When [onAddSubject] is null (an archived plan), the action is hidden
/// because subjects cannot be added to an archived plan.
class SubjectsEmptyState extends StatelessWidget {
  const SubjectsEmptyState({super.key, required this.onAddSubject});

  /// Called when the `Add subject` button is tapped.
  final VoidCallback? onAddSubject;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: Icons.label_outline,
      message: EmptyStateCopy.planNoSubjects,
      actionLabel: onAddSubject == null ? null : EmptyStateCopy.addSubject,
      onAction: onAddSubject,
      compact: true,
      bottomInset: 0,
    );
  }
}
