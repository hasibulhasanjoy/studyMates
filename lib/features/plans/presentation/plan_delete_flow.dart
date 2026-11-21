import 'package:flutter/material.dart';

import 'providers/plan_subject_edit_controller.dart';

/// The outcome of the shared delete flow.
enum DeleteFlowOutcome {
  /// The item was deleted.
  deleted,

  /// Deleting was blocked by study logs and the user chose Archive instead.
  archived,

  /// The user cancelled, or the delete failed for another reason.
  cancelled,
}

/// Confirms, deletes and offers Archive when the item has study logs.
///
/// Shared by the Add/Edit sheet (T-09) and the detail screens (T-10), so the
/// confirmation copy, the blocked message and the keys are defined once.
///
/// [delete] returns the controller result; [archive] returns `true` when the
/// archive succeeded. The caller decides what to do with the outcome (the
/// sheet closes, the detail screens pop).
Future<DeleteFlowOutcome> showDeleteWithArchiveFallback({
  required BuildContext context,
  required Future<DeleteResult> Function() delete,
  required Future<bool> Function() archive,
}) async {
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
  if (confirmed != true || !context.mounted) return DeleteFlowOutcome.cancelled;

  final result = await delete();
  if (!context.mounted) return DeleteFlowOutcome.cancelled;

  if (result.success) return DeleteFlowOutcome.deleted;
  if (!result.offerArchiveInstead) return DeleteFlowOutcome.cancelled;

  final archiveInstead = await showDialog<bool>(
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
  if (archiveInstead != true || !context.mounted) {
    return DeleteFlowOutcome.cancelled;
  }

  final archived = await archive();
  if (!context.mounted) return DeleteFlowOutcome.cancelled;

  return archived ? DeleteFlowOutcome.archived : DeleteFlowOutcome.cancelled;
}
