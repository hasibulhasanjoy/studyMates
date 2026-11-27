import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';
import '../../domain/settings_options.dart';

/// Signature of the time picker the Day starts at row opens.
///
/// Injecting it lets widget tests bypass the platform dial. The default is
/// [showTimePicker].
typedef DayStartTimePicker = Future<TimeOfDay?> Function({
  required BuildContext context,
  required TimeOfDay initialTime,
});

/// The Day starts at row (functional spec §7.1, FR-DSH-9/10).
///
/// Shows the current start time, opens a time picker, and only after the user
/// confirms the regrouping warning calls [onChanged] with
/// `hour * 60 + minute`. Picking the same time, cancelling the picker or
/// cancelling the warning changes nothing.
class DayStartTile extends StatelessWidget {
  const DayStartTile({
    super.key,
    required this.minutes,
    required this.onChanged,
    this.pickTime = showTimePicker,
  });

  /// Minutes after local midnight where the study day starts (0..1439).
  final int minutes;

  /// Called with the new start in minutes after the user confirms.
  final ValueChanged<int> onChanged;

  /// The time picker; tests inject a fake.
  final DayStartTimePicker pickTime;

  Future<void> _pick(BuildContext context) async {
    final TimeOfDay current = TimeOfDay(
      hour: minutes ~/ 60,
      minute: minutes % 60,
    );
    final TimeOfDay? picked = await pickTime(
      context: context,
      initialTime: current,
    );
    if (picked == null || !context.mounted) return;

    final int next = minutesFromHourMinute(picked.hour, picked.minute);
    if (next == minutes) return;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Change day start?'),
          content: const Text('This will regroup your existing history.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Change'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minTileHeight: kMinTouchTarget,
      title: const Text('Day starts at'),
      subtitle: const Text('Sessions count toward the day they start.'),
      trailing: Text(formatMinutesOfDay(minutes)),
      onTap: () => _pick(context),
    );
  }
}
