import 'package:flutter/material.dart';

import 'plan_subject_edit_sheet.dart';

/// [T-13] Placeholder Subject Picker.
///
/// A bottom sheet shown when the user taps the subject chip on Today or
/// the subject row on Session Detail.
void showSubjectPickerSheet(BuildContext context) {
  // T-13 replaces this with the real picker.
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) => _SubjectPickerSheetContent(
      onAddNew: () {
        Navigator.of(ctx).pop();
        showPlanSubjectEditSheet(context, null);
      },
      onClose: () => Navigator.of(ctx).pop(),
    ),
  );
}

class _SubjectPickerSheetContent extends StatelessWidget {
  const _SubjectPickerSheetContent({
    required this.onAddNew,
    required this.onClose,
  });

  final VoidCallback onAddNew;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = theme.bottomSheetTheme.shape;
    final borderRadius = radius is RoundedRectangleBorder
        ? radius.borderRadius
        : const BorderRadius.vertical(top: Radius.circular(28));

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: borderRadius,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Subject Picker (placeholder — T-13)',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'T-13 replaces this with the real picker.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Add new subject'),
                onPressed: onAddNew,
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: onClose, child: const Text('Close')),
            ],
          ),
        ),
      ),
    );
  }
}
