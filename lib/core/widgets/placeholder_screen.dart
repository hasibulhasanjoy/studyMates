import 'package:flutter/material.dart';

import 'settings_action.dart';

/// A reusable placeholder for every screen before it is implemented.
///
/// Each instance is marked with the ticket that will replace it, and optional
/// temporary navigation links so every destination is reachable in the shell.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.ownerTicket,
    this.showSettingsAction = false,
    this.links = const [],
  });

  final String title;
  final String ownerTicket;
  final bool showSettingsAction;
  final List<PlaceholderLink> links;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: theme.textTheme.headlineSmall),
        centerTitle: false,
        actions: [if (showSettingsAction) const SettingsAction()],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Placeholder · built in $ownerTicket',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            if (links.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                'Temporary navigation links',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              ...links.map(
                (link) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton(
                    onPressed: link.onTap,
                    child: Text(link.label),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One temporary link in a placeholder screen.
class PlaceholderLink {
  const PlaceholderLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;
}
