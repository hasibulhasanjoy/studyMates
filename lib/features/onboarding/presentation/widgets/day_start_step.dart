import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/tokens.dart';
import '../../../settings/domain/settings_options.dart';

/// Signature of the time picker the day-start tile opens.
///
/// Injecting it keeps widget tests off the platform dialog.
typedef OnboardingTimePicker = Future<TimeOfDay?> Function({
  required BuildContext context,
  required TimeOfDay initialTime,
});

/// Step 3 of onboarding: when the study day starts.
class DayStartStep extends StatelessWidget {
  const DayStartStep({
    super.key,
    required this.minutes,
    required this.onChanged,
    this.pickTime = showTimePicker,
  });

  /// Minutes after local midnight (0..1439).
  final int minutes;

  /// Called with the picked `hour * 60 + minute`.
  final ValueChanged<int> onChanged;

  /// The time picker; tests inject a fake.
  final OnboardingTimePicker pickTime;

  Future<void> _pick(BuildContext context) async {
    final TimeOfDay? picked = await pickTime(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked == null || !context.mounted) return;
    onChanged(minutesFromHourMinute(picked.hour, picked.minute));
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('When does your day start?', style: theme.textTheme.headlineSmall),
        const SizedBox(height: kOnboardingTextGap),
        Text(
          'Studying past midnight? Set when your day starts, so late-night '
          'sessions count toward the day they began.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: kSpace24),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            key: const Key('onboarding_day_start_tile'),
            minTileHeight: kMinTouchTarget,
            leading: Icon(
              Symbols.schedule,
              size: kOnboardingTileIconSize,
              color: scheme.onSurfaceVariant,
            ),
            title: const Text('Day starts at'),
            subtitle: const Text('Sessions count toward the day they start.'),
            trailing: Text(
              formatMinutesOfDay(minutes),
              style: theme.textTheme.titleMedium,
            ),
            onTap: () => _pick(context),
          ),
        ),
      ],
    );
  }
}
