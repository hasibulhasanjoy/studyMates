import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/settings_action.dart';

/// [T-28] Placeholder.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Stats', style: Theme.of(context).textTheme.headlineSmall),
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
                'Placeholder · built in T-28',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today_outlined),
              label: const Text('Open a day (Day Detail)'),
              onPressed: () {
                final today = DateTime.now();
                final date =
                    '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
                context.push('/day/$date');
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.warning_amber_outlined),
              label: const Text('Unfinished session banner'),
              onPressed: () => context.push('/end-time/placeholder'),
            ),
          ],
        ),
      ),
    );
  }
}
