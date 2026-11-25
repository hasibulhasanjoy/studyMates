import 'package:flutter/material.dart';

import 'settings_action.dart';

/// A reusable placeholder for every screen before it is implemented.
///
/// Each instance is marked with the ticket that will replace it.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.ownerTicket,
    this.showSettingsAction = false,
    this.header,
  });

  final String title;
  final String ownerTicket;
  final bool showSettingsAction;

  /// Optional content shown above the placeholder badge, e.g. the pending
  /// session banner on Stats (T-24). Renders nothing when null.
  final Widget? header;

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
            ?header,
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
          ],
        ),
      ),
    );
  }
}
