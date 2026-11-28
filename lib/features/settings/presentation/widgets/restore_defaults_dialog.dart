import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';
import '../../domain/setting_keys.dart';
import '../../domain/settings_options.dart';

/// Opens the restore-default-settings confirmation dialog (FR-SET-10).
///
/// Returns true when the user taps Restore, false when they tap Cancel, and
/// null when the dialog is dismissed (back or outside tap).
Future<bool?> showRestoreDefaultsDialog(
  BuildContext context, {
  required bool dayStartDiffers,
}) {
  return showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) =>
        RestoreDefaultsDialog(dayStartDiffers: dayStartDiffers),
  );
}

/// Confirms restoring the seven user preferences to their defaults.
///
/// The list is generated from the default constants and the Settings
/// formatters, so the dialog can never drift from the real defaults. The
/// extra regroup line appears only when the current day start differs from
/// the default.
class RestoreDefaultsDialog extends StatelessWidget {
  const RestoreDefaultsDialog({super.key, required this.dayStartDiffers});

  /// Whether the current day start is not the default 12:00 AM.
  final bool dayStartDiffers;

  static const String title = 'Restore default settings?';
  static const String intro =
      'This will reset these settings to their original values:';
  static const String footer =
      'Your plans, subjects and study logs will not change.';
  static const String cancelLabel = 'Cancel';
  static const String restoreLabel = 'Restore';

  /// The settings list, derived from the defaults so values are never typed
  /// twice.
  static List<String> get summaryLines => <String>[
    'Day starts at ${formatMinutesOfDay(SettingDefaults.dayStartMinutes)}',
    'Theme: ${formatThemeMode(SettingDefaults.themeMode)}',
    'Keep screen on: ${formatOnOff(SettingDefaults.keepScreenOn)}',
    'Show timer notification: ${formatOnOff(SettingDefaults.showTimerNotification)}',
    'Unfinished session limit: ${formatHours(SettingDefaults.unfinishedThresholdHours)}',
    'Auto-stop: ${formatHours(SettingDefaults.autoStopHours)}',
    'Minimum session length: ${formatSecondsExact(SettingDefaults.minSessionSeconds)}',
  ];

  /// The extra line shown when the current day start is not the default.
  static String get regroupLine =>
      'Your history will be regrouped to match the ${formatMinutesOfDay(SettingDefaults.dayStartMinutes)} day start.';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('restore_defaults_dialog'),
      title: const Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(intro),
            const SizedBox(height: kSpace8),
            for (final String line in summaryLines)
              Padding(
                padding: const EdgeInsets.only(bottom: kSpace4),
                child: Text(line),
              ),
            if (dayStartDiffers) ...<Widget>[
              const SizedBox(height: kSpace8),
              Text(regroupLine),
            ],
            const SizedBox(height: kSpace8),
            const Text(footer),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('restore_defaults_cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(cancelLabel),
        ),
        FilledButton(
          key: const Key('restore_defaults_confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text(restoreLabel),
        ),
      ],
    );
  }
}
