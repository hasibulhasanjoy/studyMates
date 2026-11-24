import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';

/// Headline of the empty Log list.
const String kLogEmptyTitle = 'No study logs yet.';

/// Supporting line under [kLogEmptyTitle].
const String kLogEmptyBody = 'Your sessions will show up here.';

/// Label of the empty-state button.
const String kLogEmptyAddLabel = 'Add a session';

/// Shown when there is no session at all, so the Log tab is not a blank page.
///
/// The reusable empty-state widget is T-37; this one stays specific to the Log
/// screen and takes a callback so it never reads the router directly.
class LogEmptyState extends StatelessWidget {
  /// Creates the empty state; [onAdd] opens the manual add screen.
  const LogEmptyState({super.key, required this.onAdd});

  /// Called when the user asks to add a session by hand.
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.article_outlined,
              size: kSpace32,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: kSpace16),
            Text(
              kLogEmptyTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: kSpace4),
            Text(
              kLogEmptyBody,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace24),
            FilledButton(
              key: const Key('log_empty_add_button'),
              onPressed: onAdd,
              child: const Text(kLogEmptyAddLabel),
            ),
          ],
        ),
      ),
    );
  }
}
