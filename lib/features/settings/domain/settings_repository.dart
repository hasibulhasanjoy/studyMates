import 'app_settings.dart';
import 'app_theme_mode.dart';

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

  /// Writes `last_plan_id` and `last_subject_id` together in one
  /// transaction; a null [subjectId] deletes the `last_subject_id` row.
  ///
  /// Used by the timer start (T-11). A deleted plan or subject is not
  /// detected here; consumers handle a stale id.
  Future<void> setLastUsed({required String planId, String? subjectId});
}
