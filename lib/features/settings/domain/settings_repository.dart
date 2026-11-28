import 'app_settings.dart';
import 'app_theme_mode.dart';
import 'setting_keys.dart';

import 'package:studymates/core/db/app_database.dart';

/// Typed, validated access to the settings table.
///
/// Implementations store every value as TEXT and own the validation bounds of
/// [SettingBounds] (functional spec §7.1, §9.7 FR-SET).
///
/// Reading never throws: a malformed or out-of-range stored value falls back to
/// that key's default. Writing validates first and throws
/// `InvalidSettingException` without touching the database when a value is
/// rejected.
///
/// [lastPlanId] and [lastSubjectId] are stored as plain strings with no
/// foreign key, so this repository does not check that they still exist;
/// consumers (T-13, T-14) must treat a stale id as "nothing selected".
abstract interface class SettingsRepository {
  /// Every setting as stored right now, with defaults applied.
  Future<AppSettings> read();

  /// The settings as a stream: emits the current value immediately and then
  /// every change.
  Stream<AppSettings> watch();

  /// Sets the minute after local midnight where a study day starts.
  ///
  /// Changing it regroups all history at read time (FR-DSH-9, FR-DSH-10).
  Future<void> setDayStartMinutes(int minutes);

  /// Sets the age in hours after which an active session counts as unfinished.
  Future<void> setUnfinishedThresholdHours(int hours);

  /// Sets the auto-stop delay in hours; 0 turns auto-stop off.
  Future<void> setAutoStopHours(int hours);

  /// Sets the shortest kept session length in seconds.
  Future<void> setMinSessionSeconds(int seconds);

  /// Sets the light/dark/system theme mode.
  Future<void> setThemeMode(AppThemeMode mode);

  /// Sets whether the screen stays on during the Focus Screen.
  Future<void> setKeepScreenOn(bool value);

  /// Sets whether onboarding is done (completed or skipped).
  Future<void> setOnboardingDone(bool value);

  /// Gets whether to show the persistent timer notification.
  Future<bool> getShowTimerNotification();

  /// Sets whether to show the persistent timer notification.
  Future<void> setShowTimerNotification(bool value);

  /// Watches whether to show the persistent timer notification.
  Stream<bool> watchShowTimerNotification();

  /// Generic watcher for a boolean setting key (used by the internal flags
  /// `notification_permission_asked` and `notification_hint_dismissed`).
  Stream<bool> watchGenericBool(String key);

  /// Whether the Android 13+ POST_NOTIFICATIONS runtime permission has been
  /// asked once (internal flag, not user-facing; assumption 11).
  Future<bool> getNotificationPermissionAsked();

  /// Sets whether the permission request has been made once.
  Future<void> setNotificationPermissionAsked(bool value);

  /// Whether the one-time hint card on Today has been dismissed (assumption 12).
  Future<bool> getNotificationHintDismissed();

  /// Sets whether the hint card has been dismissed.
  Future<void> setNotificationHintDismissed(bool value);

  /// One-shot read of `notification_permission_asked` from a plain
  /// [AppDatabase] (no Riverpod), so the background isolate (T-18) can use it.
  Future<bool> readNotificationPermissionAskedOnce(AppDatabase db);

  /// One-shot read of `notification_hint_dismissed` from a plain
  /// [AppDatabase] (no Riverpod), so the background isolate (T-18) can use it.
  Future<bool> readNotificationHintDismissedOnce(AppDatabase db);

  /// Writes `last_plan_id` and `last_subject_id` together in one
  /// transaction; a null [subjectId] deletes the `last_subject_id` row.
  ///
  /// Used by the timer start (T-11). A deleted plan or subject is not
  /// detected here; consumers handle a stale id.
  Future<void> setLastUsed({required String planId, String? subjectId});

  /// Restores the seven resettable preferences to their defaults (FR-SET-10).
  ///
  /// Implementations delete the rows of [kResettableSettingKeys] in one
  /// transaction, so every typed accessor falls back to its default and the
  /// settings stream emits. No default value is written into a row, and no
  /// other key, plan, subject, session or segment is touched.
  Future<void> restoreDefaults();
}

/// Whether every resettable preference already equals its default.
///
/// [AppSettings] is the effective snapshot (a missing row already maps to its
/// default), so this is true on a fresh database and false after a single
/// change of any of the seven keys. The excluded keys are ignored on purpose;
/// see [kResettableSettingKeys].
bool appSettingsAtDefaults(AppSettings settings) {
  return settings.dayStartMinutes == SettingDefaults.dayStartMinutes &&
      settings.themeMode == SettingDefaults.themeMode &&
      settings.keepScreenOn == SettingDefaults.keepScreenOn &&
      settings.showTimerNotification == SettingDefaults.showTimerNotification &&
      settings.unfinishedThresholdHours ==
          SettingDefaults.unfinishedThresholdHours &&
      settings.autoStopHours == SettingDefaults.autoStopHours &&
      settings.minSessionSeconds == SettingDefaults.minSessionSeconds;
}
