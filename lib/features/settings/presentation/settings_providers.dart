import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../data/settings_repository_impl.dart';
import '../domain/app_settings.dart';
import '../domain/app_theme_mode.dart';
import '../domain/setting_keys.dart';
import '../domain/settings_repository.dart';

/// Builds a [SettingsRepositoryImpl] from the app database.
///
/// No singleton; T-18 creates a second instance in the background isolate
/// with its own connection.
SettingsRepository buildSettingsRepository(AppDatabase db) {
  return SettingsRepositoryImpl(db);
}

/// [settingsRepositoryProvider] builds the repository from the app database.
///
/// Override with a mock in tests.
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return buildSettingsRepository(db);
});

/// All settings as a reactive stream: current value immediately, then each
/// change. Uses `.distinct()` so writing the same value twice produces only
/// one emission.
final appSettingsProvider = StreamProvider<AppSettings>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.watch();
});

// ---------------------------------------------------------------------------
// Per-field providers
//
// Each one watches `appSettingsProvider` and extracts one field using `.when()`.
// Only the extracted field is compared for equality, so Riverpod correctly
// notifies consumers only when that specific field changes (group G test).
// ---------------------------------------------------------------------------

/// Minutes after local midnight where a study day starts (0..1439).
final dayStartMinutesProvider = Provider<int>((ref) {
  final s = ref.watch(appSettingsProvider);
  return s.when(
    data: (data) => data.dayStartMinutes,
    loading: () => AppSettings.defaults().dayStartMinutes,
    error: (_, __) => AppSettings.defaults().dayStartMinutes,
  );
});

/// Age in hours after which an active session counts as unfinished.
final unfinishedThresholdHoursProvider = Provider<int>((ref) {
  final s = ref.watch(appSettingsProvider);
  return s.when(
    data: (data) => data.unfinishedThresholdHours,
    loading: () => AppSettings.defaults().unfinishedThresholdHours,
    error: (_, __) => AppSettings.defaults().unfinishedThresholdHours,
  );
});

/// Auto-stop delay in hours; 0 means off.
final autoStopHoursProvider = Provider<int>((ref) {
  final s = ref.watch(appSettingsProvider);
  return s.when(
    data: (data) => data.autoStopHours,
    loading: () => AppSettings.defaults().autoStopHours,
    error: (_, __) => AppSettings.defaults().autoStopHours,
  );
});

/// Shortest kept session length in seconds.
final minSessionSecondsProvider = Provider<int>((ref) {
  final s = ref.watch(appSettingsProvider);
  return s.when(
    data: (data) => data.minSessionSeconds,
    loading: () => AppSettings.defaults().minSessionSeconds,
    error: (_, __) => AppSettings.defaults().minSessionSeconds,
  );
});

/// Last used plan id, or null if none has been used yet.
final lastPlanIdProvider = Provider<String?>((ref) {
  final s = ref.watch(appSettingsProvider);
  return s.when(
    data: (data) => data.lastPlanId,
    loading: () => null,
    error: (_, __) => null,
  );
});

/// Last used subject id, or null if none has been used yet.
final lastSubjectIdProvider = Provider<String?>((ref) {
  final s = ref.watch(appSettingsProvider);
  return s.when(
    data: (data) => data.lastSubjectId,
    loading: () => null,
    error: (_, __) => null,
  );
});

/// Theme mode as [AppThemeMode] (domain enum, no Flutter imports).
///
/// T-34 wires this into [MaterialApp] via a tiny mapper in `presentation/`.
final appThemeModeProvider = Provider<AppThemeMode>((ref) {
  final s = ref.watch(appSettingsProvider);
  return s.when(
    data: (data) => data.themeMode,
    loading: () => AppThemeMode.system,
    error: (_, __) => AppThemeMode.system,
  );
});

/// Keep screen on while the Focus Screen is open.
final keepScreenOnProvider = Provider<bool>((ref) {
  final s = ref.watch(appSettingsProvider);
  return s.when(
    data: (data) => data.keepScreenOn,
    loading: () => AppSettings.defaults().keepScreenOn,
    error: (_, __) => AppSettings.defaults().keepScreenOn,
  );
});

/// Whether to show the persistent timer notification.
final showTimerNotificationProvider = StreamProvider<bool>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.watchShowTimerNotification();
});

/// Whether the Android 13+ POST_NOTIFICATIONS runtime permission has been
/// asked once (internal flag, not user-facing; assumption 11).
final notificationPermissionAskedProvider = StreamProvider<bool>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.watchGenericBool(SettingKeys.notificationPermissionAsked);
});

/// Whether the one-time hint card on Today has been dismissed (assumption 12).
final notificationHintDismissedProvider = StreamProvider<bool>((ref) {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.watchGenericBool(SettingKeys.notificationHintDismissed);
});

/// Whether onboarding is done, or null while the first read is in flight.
///
/// The router needs to tell "not done yet" apart from "not loaded yet", so it
/// cannot use [onboardingDoneProvider] (which maps loading to the default).
final onboardingDoneOrNullProvider = Provider<bool?>((ref) {
  final s = ref.watch(appSettingsProvider);
  return s.when(
    data: (data) => data.onboardingDone,
    loading: () => null,
    error: (_, __) => null,
  );
});

/// Whether onboarding is done (completed or skipped).
final onboardingDoneProvider = Provider<bool>((ref) {
  final s = ref.watch(appSettingsProvider);
  return s.when(
    data: (data) => data.onboardingDone,
    loading: () => AppSettings.defaults().onboardingDone,
    error: (_, __) => AppSettings.defaults().onboardingDone,
  );
});
