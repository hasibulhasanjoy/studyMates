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
    required this.lastProjectId,
    required this.lastSubjectId,
    required this.themeMode,
    required this.keepScreenOn,
    required this.onboardingDone,
  });

  /// Every key at its default, as returned for a fresh database.
  factory AppSettings.defaults() => const AppSettings(
    dayStartMinutes: SettingDefaults.dayStartMinutes,
    unfinishedThresholdHours: SettingDefaults.unfinishedThresholdHours,
    autoStopHours: SettingDefaults.autoStopHours,
    minSessionSeconds: SettingDefaults.minSessionSeconds,
    lastProjectId: SettingDefaults.lastProjectId,
    lastSubjectId: SettingDefaults.lastSubjectId,
    themeMode: SettingDefaults.themeMode,
    keepScreenOn: SettingDefaults.keepScreenOn,
    onboardingDone: SettingDefaults.onboardingDone,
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
      lastProjectId: _readId(rows, SettingKeys.lastProjectId),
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

  /// Last used project id, or null if none has been used yet.
  final String? lastProjectId;

  /// Last used subject id, or null if none has been used yet.
  final String? lastSubjectId;

  /// Light, dark or follow the system.
  final AppThemeMode themeMode;

  /// Keep the screen on while the Focus Screen is open.
  final bool keepScreenOn;

  /// Onboarding has been completed or skipped.
  final bool onboardingDone;

  AppSettings copyWith({
    int? dayStartMinutes,
    int? unfinishedThresholdHours,
    int? autoStopHours,
    int? minSessionSeconds,
    Object? lastProjectId = _unset,
    Object? lastSubjectId = _unset,
    AppThemeMode? themeMode,
    bool? keepScreenOn,
    bool? onboardingDone,
  }) {
    return AppSettings(
      dayStartMinutes: dayStartMinutes ?? this.dayStartMinutes,
      unfinishedThresholdHours:
          unfinishedThresholdHours ?? this.unfinishedThresholdHours,
      autoStopHours: autoStopHours ?? this.autoStopHours,
      minSessionSeconds: minSessionSeconds ?? this.minSessionSeconds,
      lastProjectId: identical(lastProjectId, _unset)
          ? this.lastProjectId
          : lastProjectId as String?,
      lastSubjectId: identical(lastSubjectId, _unset)
          ? this.lastSubjectId
          : lastSubjectId as String?,
      themeMode: themeMode ?? this.themeMode,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      onboardingDone: onboardingDone ?? this.onboardingDone,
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
      lastProjectId == other.lastProjectId &&
      lastSubjectId == other.lastSubjectId &&
      themeMode == other.themeMode &&
      keepScreenOn == other.keepScreenOn &&
      onboardingDone == other.onboardingDone;

  @override
  int get hashCode => Object.hash(
    dayStartMinutes,
    unfinishedThresholdHours,
    autoStopHours,
    minSessionSeconds,
    lastProjectId,
    lastSubjectId,
    themeMode,
    keepScreenOn,
    onboardingDone,
  );

  @override
  String toString() =>
      'AppSettings('
      'dayStartMinutes: $dayStartMinutes, '
      'unfinishedThresholdHours: $unfinishedThresholdHours, '
      'autoStopHours: $autoStopHours, '
      'minSessionSeconds: $minSessionSeconds, '
      'lastProjectId: $lastProjectId, '
      'lastSubjectId: $lastSubjectId, '
      'themeMode: $themeMode, '
      'keepScreenOn: $keepScreenOn, '
      'onboardingDone: $onboardingDone)';
}
