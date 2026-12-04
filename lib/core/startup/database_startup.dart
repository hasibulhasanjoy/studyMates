import 'package:flutter/foundation.dart';

import '../db/app_database.dart';
import '../db/database_location.dart';

/// Opens the app database before the first frame, or returns `null` after
/// reporting a failure.
///
/// [open] builds the instance (the on-device connection by default) and is
/// injectable so tests can use a broken file. Any failure, whether it comes
/// from resolving the database file, migrating or applying the connection
/// pragmas, is logged, the connection is closed and `null` is returned so the
/// caller can show the startup failure screen instead of a blank window.
Future<AppDatabase?> openDatabaseForStartup({
  AppDatabase Function() open = _openOnDeviceDatabase,
}) async {
  AppDatabase? db;
  try {
    db = open();
    await db.doWhenOpened((_) async {});
    return db;
  } catch (error, stackTrace) {
    debugPrint('StudyMate: the local database could not be opened: $error');
    if (kDebugMode) {
      debugPrintStack(stackTrace: stackTrace, maxFrames: 8);
    }
    if (db != null) {
      try {
        await db.close();
      } catch (_) {
        // Closing a connection that never opened is best effort.
      }
    }
    return null;
  }
}

/// Opens the database file used by the app on this device.
AppDatabase _openOnDeviceDatabase() => AppDatabase(openAppConnection());
