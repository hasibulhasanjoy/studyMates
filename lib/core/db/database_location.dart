/// Single source of truth for the app database file and its connection setup.
///
/// Both the main connection ([openAppConnection]) and the T-18 background
/// isolate connection ([openBackgroundExecutor]) must open the exact same
/// SQLite file with the exact same PRAGMAs. Nothing outside this file may
/// hard-code the database name, path or pragmas.
library;

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

/// File name (without the `.sqlite` extension) of the app database.
///
/// Passed to `driftDatabase(name: ...)` by [openAppConnection]; the background
/// connection uses the resolved [File] built from the same value.
///
/// The value predates the StudyMate rename and is kept on purpose: changing it
/// would point the app at a new, empty file and orphan existing sessions.
const String appDatabaseName = 'studymates';

/// The full database file name (`drift_flutter` appends `.sqlite`).
const String appDatabaseFileName = '$appDatabaseName.sqlite';

/// Connection-level PRAGMAs applied to every connection, main and background:
///
/// - WAL keeps writes durable and lets the two isolate connections read while
///   one writes (functional spec §16).
/// - `foreign_keys = ON` enforces the schema's RESTRICT/CASCADE rules.
/// - `busy_timeout` makes a connection wait instead of failing with
///   SQLITE_BUSY when the UI and background isolates collide.
const List<String> connectionPragmas = <String>[
  'PRAGMA journal_mode = WAL',
  'PRAGMA foreign_keys = ON',
  'PRAGMA busy_timeout = 5000',
];

/// Applies [connectionPragmas] to a raw `package:sqlite3` database.
///
/// The parameter is typed `dynamic` because sqlite3 is only a transitive
/// dependency; drift passes a `CommonDatabase` at runtime.
void configureConnection(dynamic db) {
  for (final String pragma in connectionPragmas) {
    db.execute(pragma);
  }
}

/// Resolves a directory; injectable so host tests never need the platform
/// `path_provider` channel.
typedef DocumentsDirectoryResolver = Future<Directory> Function();

/// Resolves the exact SQLite file the main connection uses.
///
/// Mirrors `drift_flutter`'s default resolution:
/// `getApplicationDocumentsDirectory()` joined with `studymates.sqlite`.
/// [openAppConnection] passes the result as `DriftNativeOptions.databasePath`,
/// so the main and background connections cannot drift apart.
Future<File> resolveDatabaseFile({
  DocumentsDirectoryResolver? documentsDirectory,
}) async {
  final Directory directory =
      await (documentsDirectory ?? getApplicationDocumentsDirectory)();
  return File('${directory.path}${Platform.pathSeparator}$appDatabaseFileName');
}

/// Opens the real app connection on a file database with the shared PRAGMAs.
///
/// Deliberately does not use `shareAcrossIsolates`: T-18 opens a second,
/// independent connection to the same file (D2).
QueryExecutor openAppConnection() {
  return driftDatabase(
    name: appDatabaseName,
    native: DriftNativeOptions(
      setup: configureConnection,
      databasePath: () async => (await resolveDatabaseFile()).path,
    ),
  );
}

/// Opens an independent background connection to [file].
///
/// A plain [NativeDatabase] in the current isolate: no `DriftIsolate`, no
/// shared server. WAL plus the busy timeout make it safe next to the app's
/// connection.
QueryExecutor openBackgroundExecutor(File file) {
  return NativeDatabase(file, setup: configureConnection);
}
