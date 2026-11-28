import 'package:drift/drift.dart' show Value;

import '../../../core/db/app_database.dart';
import 'notification_flag_reader.dart' as flag_reader;
import 'timer_notification_setting_reader.dart';
import '../domain/app_settings.dart';
import '../domain/app_theme_mode.dart';
import '../domain/invalid_setting_exception.dart';
import '../domain/setting_keys.dart';
import '../domain/settings_repository.dart';

/// Drift implementation of [SettingsRepository] over the `settings` table.
///
/// Every value is stored as TEXT; a missing row means "use the default", so
/// this class never seeds default rows. Writes are upserts on the `key` primary
/// key, `setLastUsed` writes its two rows in one transaction, and
/// [restoreDefaults] deletes the resettable rows in one transaction.
///
/// There is no singleton and no global state on purpose: T-18 builds a second
/// instance inside the background isolate with its own database connection.
class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._db);

  final AppDatabase _db;

  /// Milliseconds since the Unix epoch, used for `created_at`/`updated_at`.
  int get _nowMs => DateTime.now().toUtc().millisecondsSinceEpoch;

  @override
  Future<AppSettings> read() async {
    final List<SettingRow> rows = await _db.select(_db.settings).get();
    return AppSettings.fromRows(<String, String>{
      for (final SettingRow row in rows)
        if (row.value != null) row.key: row.value!,
    });
  }

  @override
  Stream<AppSettings> watch() {
    return _db
        .select(_db.settings)
        .watch()
        .map(
          (List<SettingRow> rows) => AppSettings.fromRows(<String, String>{
            for (final SettingRow row in rows)
              if (row.value != null) row.key: row.value!,
          }),
        )
        .distinct();
  }

  /// Inserts or replaces one row, keeping the original `created_at`.
  Future<void> _write(String key, String value) {
    return _db.transaction(() => _upsertInTransaction(key, value, _nowMs));
  }

  /// Deletes one row if it exists; used when a setting is set to null.
  Future<void> _delete(String key) {
    return (_db.delete(_db.settings)..where((row) => row.key.equals(key))).go();
  }

  void _requireRange(
    String key,
    int value,
    int min, {
    int? max,
    String? message,
  }) {
    if (value < min || (max != null && value > max)) {
      throw InvalidSettingException(
        key,
        message ?? '$key must be between $min and ${max ?? 'infinity'}',
      );
    }
  }

  @override
  Future<void> setDayStartMinutes(int minutes) async {
    _requireRange(
      SettingKeys.dayStartMinutes,
      minutes,
      SettingBounds.dayStartMinutesMin,
      max: SettingBounds.dayStartMinutesMax,
      message: 'Day start must be between 0 and 1439 minutes after midnight',
    );
    await _write(SettingKeys.dayStartMinutes, '$minutes');
  }

  @override
  Future<void> setUnfinishedThresholdHours(int hours) async {
    _requireRange(
      SettingKeys.unfinishedThresholdHours,
      hours,
      SettingBounds.unfinishedThresholdHoursMin,
      message: 'Unfinished threshold must be at least 1 hour',
    );
    await _write(SettingKeys.unfinishedThresholdHours, '$hours');
  }

  @override
  Future<void> setAutoStopHours(int hours) async {
    _requireRange(
      SettingKeys.autoStopHours,
      hours,
      SettingBounds.autoStopHoursMin,
      message: 'Auto-stop hours cannot be negative (0 means off)',
    );
    await _write(SettingKeys.autoStopHours, '$hours');
  }

  @override
  Future<void> setMinSessionSeconds(int seconds) async {
    _requireRange(
      SettingKeys.minSessionSeconds,
      seconds,
      SettingBounds.minSessionSecondsMin,
      message: 'Minimum session length cannot be negative',
    );
    await _write(SettingKeys.minSessionSeconds, '$seconds');
  }

  @override
  Future<void> setThemeMode(AppThemeMode mode) {
    return _write(SettingKeys.themeMode, mode.storedValue);
  }

  @override
  Future<void> setKeepScreenOn(bool value) {
    return _write(SettingKeys.keepScreenOn, '$value');
  }

  @override
  Future<bool> getShowTimerNotification() {
    return readShowTimerNotificationOnce(_db);
  }

  @override
  Future<void> setShowTimerNotification(bool value) {
    return _write(SettingKeys.showTimerNotification, '$value');
  }

  @override
  Stream<bool> watchShowTimerNotification() {
    return (_db.select(_db.settings)
          ..where((row) => row.key.equals(SettingKeys.showTimerNotification)))
        .watchSingleOrNull()
        .map((row) {
          final raw = row?.value;
          if (raw == 'true') return true;
          if (raw == 'false') return false;
          return SettingDefaults.showTimerNotification;
        });
  }

  @override
  Future<bool> getNotificationPermissionAsked() {
    return flag_reader.readNotificationPermissionAskedOnce(_db);
  }

  @override
  Future<void> setNotificationPermissionAsked(bool value) {
    return _write(SettingKeys.notificationPermissionAsked, '$value');
  }

  @override
  Future<bool> getNotificationHintDismissed() {
    return flag_reader.readNotificationHintDismissedOnce(_db);
  }

  @override
  Future<void> setNotificationHintDismissed(bool value) {
    return _write(SettingKeys.notificationHintDismissed, '$value');
  }

  @override
  Future<bool> readNotificationPermissionAskedOnce(AppDatabase db) {
    return flag_reader.readNotificationPermissionAskedOnce(db);
  }

  @override
  Future<bool> readNotificationHintDismissedOnce(AppDatabase db) {
    return flag_reader.readNotificationHintDismissedOnce(db);
  }

  @override
  Stream<bool> watchGenericBool(String key) {
    return (_db.select(
      _db.settings,
    )..where((row) => row.key.equals(key))).watchSingleOrNull().map((row) {
      final raw = row?.value;
      if (raw == 'true') return true;
      if (raw == 'false') return false;
      return false;
    });
  }

  @override
  Future<void> setOnboardingDone(bool value) {
    return _write(SettingKeys.onboardingDone, '$value');
  }

  @override
  Future<void> setLastUsed({required String planId, String? subjectId}) {
    return _db.transaction(() async {
      final int now = _nowMs;
      await _upsertInTransaction(SettingKeys.lastPlanId, planId, now);
      if (subjectId == null) {
        await _delete(SettingKeys.lastSubjectId);
      } else {
        await _upsertInTransaction(SettingKeys.lastSubjectId, subjectId, now);
      }
    });
  }

  @override
  Future<void> restoreDefaults() {
    return _db.transaction(() async {
      await (_db.delete(
        _db.settings,
      )..where((row) => row.key.isIn(kResettableSettingKeys))).go();
    });
  }

  Future<void> _upsertInTransaction(String key, String value, int now) async {
    final SettingRow? existing = await (_db.select(
      _db.settings,
    )..where((row) => row.key.equals(key))).getSingleOrNull();
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: key,
            value: Value<String?>(value),
            createdAt: existing?.createdAt ?? now,
            updatedAt: now,
          ),
        );
  }
}
