import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';

/// The empty state shown in Plan Detail when a plan has no visible subjects.
///
/// A simple icon, the empty-plan line from the Strings table and an
/// `Add subject` button. The reusable empty-state widget belongs to T-37, so
/// this one stays specific to subjects.
class SubjectsEmptyState extends StatelessWidget {
  const SubjectsEmptyState({super.key, required this.onAddSubject});

  /// Called when the `Add subject` button is tapped.
  ///
  /// When null (an archived plan), the button is hidden because subjects
  /// cannot be added to an archived plan.
  final VoidCallback? onAddSubject;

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
              Icons.school_outlined,
              size: kSpace32,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: kSpace16),
            Text(
              'No subjects yet. Add the first one.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: kSpace24),
            if (onAddSubject != null)
              FilledButton(
                key: const Key('empty_add_subject_button'),
                onPressed: onAddSubject,
                child: const Text('Add subject'),
              ),
          ],
        ),
      ),
    );
  }
}
