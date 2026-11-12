import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// [T-15] Placeholder.
///
/// "Stop" opens the Stop Summary sheet.  The summary sheet has three
/// buttons: "Keep going" (close sheet only), "Save" (close + pop back to Today),
/// "Discard" (close + pop back to Today).
class FocusScreen extends StatelessWidget {
  const FocusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Placeholder · built in T-15',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Focus Screen',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                'Temporary navigation links',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.close),
                label: const Text('Stop'),
                onPressed: () => showStopSummarySheet(context),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.open_in_new),
                label: const Text('Minimize (back)'),
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the Stop Summary bottom sheet.
void showStopSummarySheet(BuildContext context) {
  // T-15 replaces this with the real summary.
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) => StopSummarySheetContent(
      onSave: () {
        Navigator.of(ctx).pop(); // close sheet
        context.pop(); // back to Today
      },
      onDiscard: () {
        Navigator.of(ctx).pop(); // close sheet
        context.pop(); // back to Today
      },
      onKeepGoing: () => Navigator.of(ctx).pop(),
    ),
  );
}

/// The body widget placed inside [showStopSummarySheet].
class StopSummarySheetContent extends StatelessWidget {
  const StopSummarySheetContent({
    super.key,
    required this.onSave,
    required this.onDiscard,
    required this.onKeepGoing,
  });

  final VoidCallback onSave;
  final VoidCallback onDiscard;
  final VoidCallback onKeepGoing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = theme.bottomSheetTheme.shape;
    final borderRadius = radius is RoundedRectangleBorder
        ? radius.borderRadius
        : const BorderRadius.vertical(top: Radius.circular(28));

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: borderRadius,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Stop Summary (placeholder — T-15)',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'T-15 replaces this with the real summary.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(onPressed: onSave, child: const Text('Save')),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: onKeepGoing,
                child: const Text('Keep going'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onDiscard,
                child: Text(
                  'Discard',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
