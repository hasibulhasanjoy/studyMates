import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../plans/presentation/subject_picker_sheet.dart';

/// [T-21 / T-22] Placeholder for Session Detail / Edit.
///
/// `sessionId` is the session UUID.  When `null`, the screen is in manual-add
/// mode (reached from the Log FAB).  When non-null, it shows the given session.
class SessionDetailScreen extends StatelessWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  /// The session UUID, or `null` for manual-add mode.
  final String? sessionId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isNew = sessionId == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isNew ? 'New session' : 'Session $sessionId',
          style: theme.textTheme.headlineSmall,
        ),
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                isNew
                    ? 'Placeholder · built in T-22 (manual add)'
                    : 'Placeholder · built in T-21 (edit)',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            if (!isNew) ...[
              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.category_outlined),
                label: const Text('Subject (open picker sheet)'),
                onPressed: () => showSubjectPickerSheet(context),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.schedule),
                label: const Text('Set end time'),
                onPressed: () =>
                    context.push(AppRoutes.setEndTimePath(sessionId!)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
