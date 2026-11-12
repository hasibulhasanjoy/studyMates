import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/widgets/settings_action.dart';

/// [T-14] Placeholder.
///
/// Temporary links exercise the reachability chain in the shell.
/// Subject Picker is a bottom sheet (no route).
/// The "Unfinished session banner" link goes to Set end time.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Today', style: Theme.of(context).textTheme.headlineSmall),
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
                'Placeholder · built in T-14',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Temporary navigation links',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.radio_button_checked, size: 18),
              label: const Text('Start (go to Focus Screen)'),
              onPressed: () => context.push(AppRoutes.focus),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: Icon(Symbols.today_rounded, fill: 0, size: 18),
              label: const Text('Subject chip (open picker sheet)'),
              onPressed: () => showSubjectPickerSheet(context),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: Icon(Symbols.warning_rounded, fill: 0, size: 18),
              label: const Text('Unfinished session banner'),
              onPressed: () =>
                  context.push(AppRoutes.setEndTimePath(kPlaceholderId)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the Subject Picker bottom sheet.
void showSubjectPickerSheet(BuildContext context) {
  // T-13 replaces this with the real picker.
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (context) => const _SubjectPickerSheetContent(),
  );
}

class _SubjectPickerSheetContent extends StatelessWidget {
  const _SubjectPickerSheetContent();

  @override
  Widget build(BuildContext context) {
    final radius = Theme.of(context).bottomSheetTheme.shape;
    final shape = radius is RoundedRectangleBorder
        ? radius.borderRadius
        : BorderRadius.circular(28);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: shape,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Subject Picker (placeholder — T-13)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'T-13 replaces this with the real picker.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
