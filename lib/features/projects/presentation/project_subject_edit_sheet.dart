import 'package:flutter/material.dart';

/// [T-09] Placeholder Add / Edit Project or Subject sheet.
///
/// Shown from: Library FAB (new project), Project Detail (new subject), or
/// Subject Detail (edit subject).
void showProjectSubjectEditSheet(BuildContext context, String? projectId, {String? subjectId}) {
  // T-09 replaces this with the real form.
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) => _ProjectSubjectEditSheetContent(
      projectId: projectId,
      subjectId: subjectId,
      onClose: () => Navigator.of(ctx).pop(),
    ),
  );
}

class _ProjectSubjectEditSheetContent extends StatelessWidget {
  const _ProjectSubjectEditSheetContent({
    required this.projectId,
    required this.subjectId,
    required this.onClose,
  });

  final String? projectId;
  final String? subjectId;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = theme.bottomSheetTheme.shape;
    final borderRadius = radius is RoundedRectangleBorder
        ? radius.borderRadius
        : const BorderRadius.vertical(top: Radius.circular(28));

    final isProject = projectId == null;
    final isEdit = subjectId != null;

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isEdit
                    ? 'Edit Subject (placeholder — T-09)'
                    : isProject
                        ? 'Add Project (placeholder — T-09)'
                        : 'Add Subject (placeholder — T-09)',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'T-09 replaces this with the real form.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onClose,
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
