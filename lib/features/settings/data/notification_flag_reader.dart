import '../../../core/db/app_database.dart';
import '../domain/setting_keys.dart';

/// Reads the `notification_permission_asked` flag directly from [db].
///
/// Reads from the database on every call. Never cache: the background
/// isolate relies on this.
Future<bool> readNotificationPermissionAskedOnce(AppDatabase db) async {
  final row = await (db.select(db.settings)
        ..where((t) => t.key.equals(SettingKeys.notificationPermissionAsked)))
      .getSingleOrNull();
  final raw = row?.value;
  if (raw == 'true') return true;
  if (raw == 'false') return false;
  return SettingDefaults.notificationPermissionAsked;
}

/// Reads the `notification_hint_dismissed` flag directly from [db].
///
/// Reads from the database on every call. Never cache.
Future<bool> readNotificationHintDismissedOnce(AppDatabase db) async {
  final row = await (db.select(db.settings)
        ..where((t) => t.key.equals(SettingKeys.notificationHintDismissed)))
      .getSingleOrNull();
  final raw = row?.value;
  if (raw == 'true') return true;
  if (raw == 'false') return false;
  return SettingDefaults.notificationHintDismissed;
}