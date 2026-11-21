import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';

/// A placeholder "Recent sessions" card for Subject Detail (UI spec §5.10).
///
/// Shows only a friendly empty line until T-32 fills it with real sessions.
class RecentSessionsSection extends StatelessWidget {
  const RecentSessionsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(kSpace16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Recent sessions', style: theme.textTheme.titleMedium),
            const SizedBox(height: kSpace8),
            Text(
              'No sessions yet. Ready when you are.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
