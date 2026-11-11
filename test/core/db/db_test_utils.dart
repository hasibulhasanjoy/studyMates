import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:studymates/core/db/app_database.dart';

/// Opens a fresh in-memory database for tests.
AppDatabase openMemoryDb() => AppDatabase(NativeDatabase.memory());

/// Reads the `sql` of all explicitly created indexes from `sqlite_master`.
Future<List<QueryRow>> indexRows(AppDatabase db) {
  return db
      .customSelect(
        "SELECT name, tbl_name, sql FROM sqlite_master "
        "WHERE type = 'index' AND sql IS NOT NULL",
      )
      .get();
}
