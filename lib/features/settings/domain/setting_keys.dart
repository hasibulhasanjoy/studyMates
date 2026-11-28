/// Settings keys, their defaults and the validation bounds (functional spec
/// §7.1).
///
/// Every value in the `settings` table is TEXT; this file owns how each key is
/// named and what "missing" means, so no other file hard-codes a key or a
/// default.

library;

import 'app_theme_mode.dart';

/// Row keys of the `settings` table (functional spec §7.1).
///
/// The table is `key TEXT PK; value TEXT; created_at; updated_at` and is
/// created in T-04. This ticket neither adds keys nor writes default rows: a
/// missing row means "use the default".
final class SettingKeys {
  const SettingKeys._();

  /// Minutes after local midnight where a study day starts (0..1439).
  static const String dayStartMinutes = 'day_start_minutes';

  /// Age in hours after which an active session counts as unfinished (§8.4).
  static const String unfinishedThresholdHours = 'unfinished_threshold_hours';

  /// Auto-stop an abandoned session after this many hours; 0 means off (§8.4).
  static const String autoStopHours = 'auto_stop_hours';

  /// Shortest session length that is kept when stopping (§9.7 FR-SET-4).
  static const String minSessionSeconds = 'min_session_seconds';

  /// Last used plan id, written together with [lastSubjectId] by the timer.
  static const String lastPlanId = 'last_plan_id';

  /// Last used subject id; the row is absent when no subject was used.
  static const String lastSubjectId = 'last_subject_id';

  /// Theme mode, stored as `system`, `light` or `dark`.
  static const String themeMode = 'theme_mode';

  /// Whether the screen stays on while the Focus Screen is open.
  static const String keepScreenOn = 'keep_screen_on';

  /// Whether onboarding has been completed or skipped.
  static const String onboardingDone = 'onboarding_done';

  /// Whether to show the persistent timer notification.
  static const String showTimerNotification = 'show_timer_notification';

  /// Whether the Android 13+ POST_NOTIFICATIONS runtime permission has been
  /// asked once (internal flag, not user-facing; assumption 11).
  static const String notificationPermissionAsked =
      'notification_permission_asked';

  /// Whether the one-time hint card on Today has been dismissed (assumption 12).
  static const String notificationHintDismissed = 'notification_hint_dismissed';
}

/// The keys restored by "Restore default settings" (FR-SET-10).
///
/// These are the seven user-facing preferences whose typed accessor falls back
/// to [SettingDefaults] when the row is missing, so restoring them is a delete:
/// no default value is ever written back.
///
/// Deliberately excluded:
/// - [SettingKeys.lastPlanId] and [SettingKeys.lastSubjectId]: usage history for
///   the next timer, not a preference.
/// - [SettingKeys.onboardingDone]: first-run state; resetting it would show
///   onboarding again.
/// - [SettingKeys.notificationPermissionAsked] and
///   [SettingKeys.notificationHintDismissed]: one-shot flags about the system
///   permission request and a dismissed hint, not user preferences.
///
/// Plans, subjects, sessions and session segments live in other tables and are
/// never touched by the restore.
const List<String> kResettableSettingKeys = <String>[
  SettingKeys.dayStartMinutes,
  SettingKeys.themeMode,
  SettingKeys.keepScreenOn,
  SettingKeys.showTimerNotification,
  SettingKeys.unfinishedThresholdHours,
  SettingKeys.autoStopHours,
  SettingKeys.minSessionSeconds,
];

/// Defaults returned for a missing row (functional spec §7.1, UI spec §5.11).
///
/// These are the only defaults in the app and they are never written to the
/// database; `AppSettings.fromRows` applies them when reading.
final class SettingDefaults {
  const SettingDefaults._();

  static const int dayStartMinutes = 0;
  static const int unfinishedThresholdHours = 8;
  static const int autoStopHours = 0;
  static const int minSessionSeconds = 60;
  static const String? lastPlanId = null;
  static const String? lastSubjectId = null;
  static const AppThemeMode themeMode = AppThemeMode.system;
  static const bool keepScreenOn = true;
  static const bool onboardingDone = false;
  static const bool showTimerNotification = true;
  static const bool notificationPermissionAsked = false;
  static const bool notificationHintDismissed = false;
}

/// Validation bounds for the numeric settings.
///
/// Only [dayStartMinutes] range is specified (functional spec §7.1: minutes
/// after midnight, 0-1439). The other bounds are assumptions made by this
/// ticket: they are minimal sanity checks so a corrupt or malicious write
/// cannot put the app in a state the timer or recovery logic cannot handle.
/// Nothing here is a business rule; a tighter bound, if the owner wants one,
/// only changes these constants.
final class SettingBounds {
  const SettingBounds._();

  /// Earliest study-day start (spec §7.1).
  static const int dayStartMinutesMin = 0;

  /// Latest study-day start (spec §7.1). 1439 is 11:59 PM.
  static const int dayStartMinutesMax = 1439;

  /// Assumption: an unfinished session is at least one hour old to be flagged;
  /// zero or negative would flag a session the moment it starts.
  static const int unfinishedThresholdHoursMin = 1;

  /// Assumption: auto-stop is a count of whole hours, 0 meaning off, so it
  /// cannot be negative.
  static const int autoStopHoursMin = 0;

  /// Assumption: a zero minimum keeps every session, so it is allowed; only
  /// negative values are invalid.
  static const int minSessionSecondsMin = 0;
}
