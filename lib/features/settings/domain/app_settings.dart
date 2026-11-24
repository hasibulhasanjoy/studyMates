import 'app_theme_mode.dart';
import 'setting_keys.dart';

/// A typed snapshot of every setting (functional spec §7.1).
///
/// Study-day grouping is NOT stored here. A day key is always computed at read
/// time from a session's `started_at` and the current [dayStartMinutes]
/// (functional spec §11, FR-DSH-9/10); changing [dayStartMinutes] only has to
/// make the settings stream emit so consumers rebuild.
final class AppSettings {
  const AppSettings({
    required this.dayStartMinutes,
    required this.unfinishedThresholdHours,
    required this.autoStopHours,
    required this.minSessionSeconds,
    required this.lastPlanId,
    required this.lastSubjectId,
    required this.themeMode,
    required this.keepScreenOn,
    required this.onboardingDone,
    this.showTimerNotification = true,
    this.notificationPermissionAsked = false,
    this.notificationHintDismissed = false,
  });

  /// Every key at its default, as returned for a fresh database.
  factory AppSettings.defaults() => const AppSettings(
    dayStartMinutes: SettingDefaults.dayStartMinutes,
    unfinishedThresholdHours: SettingDefaults.unfinishedThresholdHours,
    autoStopHours: SettingDefaults.autoStopHours,
    minSessionSeconds: SettingDefaults.minSessionSeconds,
    lastPlanId: SettingDefaults.lastPlanId,
    lastSubjectId: SettingDefaults.lastSubjectId,
    themeMode: SettingDefaults.themeMode,
    keepScreenOn: SettingDefaults.keepScreenOn,
    onboardingDone: SettingDefaults.onboardingDone,
    showTimerNotification: SettingDefaults.showTimerNotification,
  );

  /// Parses raw `key -> value` rows; a missing key yields its default.
  ///
  /// Pure and total: a malformed or out-of-range stored value falls back to
  /// that key's default instead of throwing, so a corrupt row can never crash
  /// the app. `null` values (allowed by the column) are treated as malformed.
  factory AppSettings.fromRows(Map<String, String> rows) {
    return AppSettings(
      dayStartMinutes: _readInt(
        rows,
        SettingKeys.dayStartMinutes,
        SettingDefaults.dayStartMinutes,
        SettingBounds.dayStartMinutesMin,
        SettingBounds.dayStartMinutesMax,
      ),
      unfinishedThresholdHours: _readInt(
        rows,
        SettingKeys.unfinishedThresholdHours,
        SettingDefaults.unfinishedThresholdHours,
        SettingBounds.unfinishedThresholdHoursMin,
        null,
      ),
      autoStopHours: _readInt(
        rows,
        SettingKeys.autoStopHours,
        SettingDefaults.autoStopHours,
        SettingBounds.autoStopHoursMin,
        null,
      ),
      minSessionSeconds: _readInt(
        rows,
        SettingKeys.minSessionSeconds,
        SettingDefaults.minSessionSeconds,
        SettingBounds.minSessionSecondsMin,
        null,
      ),
      lastPlanId: _readId(rows, SettingKeys.lastPlanId),
      lastSubjectId: _readId(rows, SettingKeys.lastSubjectId),
      themeMode: AppThemeMode.fromStored(
        rows[SettingKeys.themeMode] ?? SettingDefaults.themeMode.storedValue,
      ),
      keepScreenOn: _readBool(
        rows[SettingKeys.keepScreenOn],
        SettingDefaults.keepScreenOn,
      ),
      onboardingDone: _readBool(
        rows[SettingKeys.onboardingDone],
        SettingDefaults.onboardingDone,
      ),
      showTimerNotification: _readBool(
        rows[SettingKeys.showTimerNotification],
        SettingDefaults.showTimerNotification,
      ),
      notificationPermissionAsked: _readBool(
        rows[SettingKeys.notificationPermissionAsked],
        SettingDefaults.notificationPermissionAsked,
      ),
      notificationHintDismissed: _readBool(
        rows[SettingKeys.notificationHintDismissed],
        SettingDefaults.notificationHintDismissed,
      ),
    );
  }

  /// Minutes after local midnight where a study day starts (0..1439).
  final int dayStartMinutes;

  /// Age in hours after which an active session counts as unfinished.
  final int unfinishedThresholdHours;

  /// Auto-stop an abandoned session after this many hours; 0 means off.
  final int autoStopHours;

  /// Shortest session length kept when stopping, in seconds.
  final int minSessionSeconds;

  /// Last used plan id, or null if none has been used yet.
  final String? lastPlanId;

  /// Last used subject id, or null if none has been used yet.
  final String? lastSubjectId;

  /// Light, dark or follow the system.
  final AppThemeMode themeMode;

  /// Keep the screen on while the Focus Screen is open.
  final bool keepScreenOn;

  /// Onboarding has been completed or skipped.
  final bool onboardingDone;

  /// Whether to show the persistent timer notification.
  final bool showTimerNotification;

  /// Whether the Android 13+ POST_NOTIFICATIONS runtime permission has been
  /// asked once (internal flag, not user-facing; assumption 11).
  final bool notificationPermissionAsked;

  /// Whether the one-time hint card on Today has been dismissed (assumption 12).
  final bool notificationHintDismissed;

  AppSettings copyWith({
    int? dayStartMinutes,
    int? unfinishedThresholdHours,
    int? autoStopHours,
    int? minSessionSeconds,
    Object? lastPlanId = _unset,
    Object? lastSubjectId = _unset,
    AppThemeMode? themeMode,
    bool? keepScreenOn,
    bool? onboardingDone,
    bool? showTimerNotification,
    bool? notificationPermissionAsked,
    bool? notificationHintDismissed,
  }) {
    return AppSettings(
      dayStartMinutes: dayStartMinutes ?? this.dayStartMinutes,
      unfinishedThresholdHours:
          unfinishedThresholdHours ?? this.unfinishedThresholdHours,
      autoStopHours: autoStopHours ?? this.autoStopHours,
      minSessionSeconds: minSessionSeconds ?? this.minSessionSeconds,
      lastPlanId: identical(lastPlanId, _unset)
          ? this.lastPlanId
          : lastPlanId as String?,
      lastSubjectId: identical(lastSubjectId, _unset)
          ? this.lastSubjectId
          : lastSubjectId as String?,
      themeMode: themeMode ?? this.themeMode,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      showTimerNotification:
          showTimerNotification ?? this.showTimerNotification,
      notificationPermissionAsked:
          notificationPermissionAsked ?? this.notificationPermissionAsked,
      notificationHintDismissed:
          notificationHintDismissed ?? this.notificationHintDismissed,
    );
  }

  static const Object _unset = Object();
  static int _readInt(
    Map<String, String> rows,
    String key,
    int fallback,
    int min,
    int? max,
  ) {
    final String? raw = rows[key];
    if (raw == null) return fallback;
    final int? value = int.tryParse(raw);
    if (value == null || value < min || (max != null && value > max)) {
      return fallback;
    }
    return value;
  }

  static String? _readId(Map<String, String> rows, String key) {
    final String? raw = rows[key];
    return (raw == null || raw.isEmpty) ? null : raw;
  }

  static bool _readBool(String? raw, bool fallback) {
    if (raw == 'true') return true;
    if (raw == 'false') return false;
    return fallback;
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      dayStartMinutes == other.dayStartMinutes &&
      unfinishedThresholdHours == other.unfinishedThresholdHours &&
      autoStopHours == other.autoStopHours &&
      minSessionSeconds == other.minSessionSeconds &&
      lastPlanId == other.lastPlanId &&
      lastSubjectId == other.lastSubjectId &&
      themeMode == other.themeMode &&
      keepScreenOn == other.keepScreenOn &&
      onboardingDone == other.onboardingDone &&
      showTimerNotification == other.showTimerNotification &&
      notificationPermissionAsked == other.notificationPermissionAsked &&
      notificationHintDismissed == other.notificationHintDismissed;

  @override
  int get hashCode => Object.hash(
    dayStartMinutes,
    unfinishedThresholdHours,
    autoStopHours,
    minSessionSeconds,
    lastPlanId,
    lastSubjectId,
    themeMode,
    keepScreenOn,
    onboardingDone,
    showTimerNotification,
    notificationPermissionAsked,
    notificationHintDismissed,
  );

  @override
  String toString() =>
      'AppSettings('
      'dayStartMinutes: $dayStartMinutes, '
      'unfinishedThresholdHours: $unfinishedThresholdHours, '
      'autoStopHours: $autoStopHours, '
      'minSessionSeconds: $minSessionSeconds, '
      'lastPlanId: $lastPlanId, '
      'lastSubjectId: $lastSubjectId, '
      'themeMode: $themeMode, '
      'keepScreenOn: $keepScreenOn, '
      'onboardingDone: $onboardingDone, '
      'showTimerNotification: $showTimerNotification, '
      'notificationPermissionAsked: $notificationPermissionAsked, '
      'notificationHintDismissed: $notificationHintDismissed)';
}
