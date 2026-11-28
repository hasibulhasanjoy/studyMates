import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/theme/tokens.dart';
import '../../timer/domain/notification_gateway.dart';
import '../../timer/presentation/providers/notification_permission_provider.dart';
import '../domain/app_settings.dart';
import '../domain/settings_options.dart';
import 'providers/package_info_provider.dart';
import 'restore_defaults_controller.dart';
import 'settings_providers.dart';
import 'widgets/day_start_tile.dart';
import 'widgets/export_csv_tile.dart';
import 'widgets/notification_switch_tile.dart';
import 'widgets/restore_defaults_dialog.dart';
import 'widgets/settings_section_header.dart';
import 'widgets/theme_mode_tile.dart';
import 'widgets/value_choice_tile.dart';

/// Settings (UI spec §5.11, functional spec FR-SET-1..9, FR-DSH-9/10).
///
/// Every row reads from [appSettingsProvider] and writes through the
/// repository; the settings stream then rebuilds this screen and all
/// consumers (theme, day grouping, notification). Day-start changes regroup
/// Log and Stats because those screens compute day keys at read time.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.pickDayStartTime});

  /// Injected by widget tests to bypass the platform time picker.
  final DayStartTimePicker? pickDayStartTime;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<AppSettings> settings = ref.watch(appSettingsProvider);
    final NotificationPermissionStatus? permission = ref
        .watch(notificationPermissionProvider)
        .value;
    final PackageInfo? packageInfo = ref.watch(packageInfoProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: Text('Settings', style: theme.textTheme.headlineSmall),
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: settings.when(
        data: (AppSettings value) => _SettingsList(
          settings: value,
          permission: permission,
          packageInfo: packageInfo,
          pickDayStartTime: pickDayStartTime,
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace stackTrace) =>
            _SettingsError(onRetry: () => ref.invalidate(appSettingsProvider)),
      ),
    );
  }
}

class _SettingsList extends ConsumerWidget {
  const _SettingsList({
    required this.settings,
    required this.permission,
    required this.packageInfo,
    required this.pickDayStartTime,
  });

  final AppSettings settings;
  final NotificationPermissionStatus? permission;
  final PackageInfo? packageInfo;
  final DayStartTimePicker? pickDayStartTime;

  /// Runs one restore attempt and reports the outcome as a snackbar.
  ///
  /// The controller ignores a second tap while the dialog is open or the
  /// transaction is running, so this callback never opens a second dialog.
  Future<void> _restoreDefaults(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
  ) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final RestoreDefaultsOutcome? outcome = await ref
        .read(restoreDefaultsControllerProvider)
        .restore(
          settings,
          confirm: ({required bool dayStartDiffers}) =>
              showRestoreDefaultsDialog(
                context,
                dayStartDiffers: dayStartDiffers,
              ),
        );
    if (outcome == null || !messenger.mounted) return;

    final String message = switch (outcome) {
      RestoreDefaultsOutcome.alreadyDefault =>
        'Settings are already at their defaults',
      RestoreDefaultsOutcome.restored => 'Settings restored to defaults',
      RestoreDefaultsOutcome.failed => "Couldn't restore settings. Try again.",
    };
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(settingsRepositoryProvider);

    return ListView(
      key: const Key('settings_list'),
      padding: const EdgeInsets.fromLTRB(
        kScreenPaddingH,
        kSpace8,
        kScreenPaddingH,
        kSpace32,
      ),
      children: <Widget>[
        const SettingsSectionHeader('Study day'),
        DayStartTile(
          key: const Key('day_start_tile'),
          minutes: settings.dayStartMinutes,
          pickTime: pickDayStartTime ?? showTimePicker,
          onChanged: (int minutes) {
            repo.setDayStartMinutes(minutes);
          },
        ),
        const SettingsSectionHeader('Appearance'),
        ThemeModeTile(
          key: const Key('theme_mode_segmented'),
          mode: themeModeFromSetting(settings.themeMode),
          onChanged: (ThemeMode mode) {
            repo.setThemeMode(appThemeModeFromThemeMode(mode));
          },
        ),
        const SettingsSectionHeader('Focus'),
        SwitchListTile(
          key: const Key('keep_screen_on_switch'),
          minTileHeight: kMinTouchTarget,
          title: const Text('Keep screen on during focus'),
          value: settings.keepScreenOn,
          onChanged: (bool value) {
            repo.setKeepScreenOn(value);
          },
        ),
        NotificationSwitchTile(
          key: const Key('show_timer_notification_switch'),
          value: settings.showTimerNotification,
          permission: permission,
          onChanged: (bool value) {
            repo.setShowTimerNotification(value);
          },
        ),
        const SettingsSectionHeader('Session handling'),
        ValueChoiceTile(
          key: const Key('unfinished_threshold_tile'),
          title: 'Unfinished session threshold',
          subtitle: 'Ask to set an end time after this long.',
          value: settings.unfinishedThresholdHours,
          presets: kUnfinishedThresholdHourPresets,
          formatValue: formatHours,
          onChanged: (int hours) {
            repo.setUnfinishedThresholdHours(hours);
          },
        ),
        ValueChoiceTile(
          key: const Key('auto_stop_tile'),
          title: 'Auto-stop',
          subtitle:
              'Automatically end a forgotten running session after this long.',
          value: settings.autoStopHours,
          presets: kAutoStopHourPresets,
          formatValue: formatHours,
          onChanged: (int hours) {
            repo.setAutoStopHours(hours);
          },
        ),
        ValueChoiceTile(
          key: const Key('min_session_tile'),
          title: 'Minimum session length',
          subtitle: 'Shorter sessions ask to save or discard.',
          value: settings.minSessionSeconds,
          presets: kMinSessionSecondPresets,
          formatValue: formatSeconds,
          onChanged: (int seconds) {
            repo.setMinSessionSeconds(seconds);
          },
        ),
        const SettingsSectionHeader('More'),
        ListTile(
          key: const Key('manage_plans_subjects'),
          minTileHeight: kMinTouchTarget,
          title: const Text('Manage Plans and Subjects'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(AppRoutes.library),
        ),
        const ExportCsvTile(),
        ListTile(
          key: const Key('about_tile'),
          minTileHeight: kMinTouchTarget,
          title: const Text('About'),
          subtitle: const Text('StudyMates'),
          trailing: packageInfo == null
              ? const SizedBox.shrink()
              : Text(
                  'Version ${packageInfo!.version} '
                  '(${packageInfo!.buildNumber})',
                ),
        ),
        const SettingsSectionHeader('Defaults'),
        ListTile(
          key: const Key('restore_defaults_tile'),
          minTileHeight: kMinTouchTarget,
          leading: const Icon(Symbols.restart_alt),
          title: const Text('Restore default settings'),
          subtitle: const Text(
            'Reset preferences. Your study data is not affected.',
          ),
          onTap: () => _restoreDefaults(context, ref, settings),
        ),
      ],
    );
  }
}

class _SettingsError extends StatelessWidget {
  const _SettingsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(kScreenPaddingH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Could not load settings.',
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: kSpace8),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
