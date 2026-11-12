import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/widgets/settings_action.dart';

/// [T-19] Placeholder.
///
/// Log tab: list of past sessions with a FAB to add a new session manually.
class LogScreen extends StatelessWidget {
  const LogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Log', style: Theme.of(context).textTheme.headlineSmall),
        centerTitle: false,
        actions: const [SettingsAction()],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Placeholder · built in T-19',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(Icons.article_outlined),
              label: const Text('Open a session (Session Detail)'),
              onPressed: () =>
                  context.push(AppRoutes.sessionDetailPath(kPlaceholderId)),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push(AppRoutes.sessionNew),
        tooltip: 'Add session manually',
        child: const Icon(Icons.add),
      ),
    );
  }
}
