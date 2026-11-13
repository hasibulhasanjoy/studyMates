import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/tokens.dart';

/// [T-34] Placeholder.  Settings is reached from the gear icon on every tab.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Settings',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(kScreenPaddingH),
        children: [
          _tile(
            context,
            key: const Key('manage_plans_subjects'),
            icon: Icons.folder_outlined,
            label: 'Manage Plans and Subjects',
            onTap: () => context.push(AppRoutes.library),
          ),
          const SizedBox(height: kSpace8),
          _tile(
            context,
            icon: Icons.play_circle_outline,
            label: 'Open onboarding (temporary)',
            onTap: () => context.push(AppRoutes.onboarding),
          ),
          const SizedBox(height: kSpace24),
          Container(
            padding: const EdgeInsets.all(kSpace12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(kRadiusButton),
            ),
            child: Text(
              'Placeholder · built in T-34',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ListTile(
      key: key,
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadiusButton),
      ),
      tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
    );
  }
}
