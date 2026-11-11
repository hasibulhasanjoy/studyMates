import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../id/new_id.dart';
import 'converters.dart'; // needed so the generated .g.dart can see the enums
import 'tables.dart';

part 'app_database.g.dart';

/// Color of the seeded default project ("General").
///
/// Equals the Indigo subject color in the theme tokens
/// (`indigo` in lib/core/theme/tokens.dart) as an ARGB int.
const int defaultProjectColorArgb = 0xFF5B5BD6;

/// Name of the seeded default project.
const String defaultProjectName = 'General';

/// File name (without extension) of the app database; T-18 reuses this.
const String appDatabaseName = 'studymates';

/// Runs connection-level setup on the raw sqlite3 database before drift is
/// fully ready.
///
/// The parameter is the raw `package:sqlite3` database object
/// (`Database`/`CommonDatabase`); it is typed `dynamic` because sqlite3 is
/// only a transitive dependency (drift/drift_flutter use it internally) and a
/// direct import would violate `depend_on_referenced_packages`.
///
/// - WAL keeps writes durable and cheap for the offline-first app (§16).
/// - `busy_timeout` makes the future background isolate (T-18) wait instead
///   of failing with SQLITE_BUSY when the two connections collide.
void configureConnection(dynamic db) {
  db.execute('PRAGMA journal_mode = WAL');
  db.execute('PRAGMA busy_timeout = 5000');
}

/// Opens the real app connection: a file database in the app documents
/// directory, with WAL and busy timeout configured.
///
/// Does not enable `shareAcrossIsolates`; T-18 decides how the second
/// connection is made.
QueryExecutor openAppConnection() {
  return driftDatabase(
    name: appDatabaseName,
    native: const DriftNativeOptions(setup: configureConnection),
  );
}

/// The single app database instance provided to the widget tree via
/// [appDatabaseProvider].
@DriftDatabase(tables: [Projects, Subjects, Sessions, SessionSegments, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedDefaultProject();
        },
        onUpgrade: (m, from, to) async {
          // Step-by-step migration skeleton. Each future schema version adds
          // exactly one sequential step here, guarded by its starting
          // version, so upgrades run one step at a time:
          //
          //   if (from < 2) {
          //     // v1 -> v2 changes.
          //   }
          //   if (from < 3) {
          //     // v2 -> v3 changes.
          //   }
          //
          // Nothing to do at schema version 1.
        },
        beforeOpen: (details) async {
          // Foreign keys must be enabled per connection; this runs for every
          // executor (app, in-memory tests) outside a transaction.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> _seedDefaultProject() async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await into(projects).insert(
      ProjectsCompanion.insert(
        id: newId(),
        name: defaultProjectName,
        color: defaultProjectColorArgb,
        icon: 'book',
        isArchived: const Value(false),
        isDefault: const Value(true),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
}

/// Provides the app-wide [AppDatabase]; overridden with a value in `main()`
/// and in tests.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError(
    'appDatabaseProvider must be overridden with the app database instance',
  ),
);
