import '../../../core/db/app_database.dart';
import '../domain/setting_keys.dart';

/// Reads the `show_timer_notification` setting directly from [db].
///
/// Reads from the database on every call. Never cache: the background isolate
/// relies on this.
Future<bool> readShowTimerNotificationOnce(AppDatabase db) async {
  final row = await (db.select(db.settings)
        ..where((t) => t.key.equals(SettingKeys.showTimerNotification)))
      .getSingleOrNull();
  final raw = row?.value;
  if (raw == 'true') return true;
  if (raw == 'false') return false;
  return SettingDefaults.showTimerNotification;
}
