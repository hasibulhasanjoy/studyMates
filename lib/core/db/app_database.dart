import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../id/new_id.dart';
import 'converters.dart'; // needed so the generated .g.dart can see the enums
import 'database_location.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Color of the seeded default plan ("General").
///
/// Equals the Indigo subject color in the theme tokens
/// (`indigo` in lib/core/theme/tokens.dart) as an ARGB int.
const int defaultPlanColorArgb = 0xFF5B5BD6;

/// Name of the seeded default plan.
const String defaultPlanName = 'General';

/// The single app database instance provided to the widget tree via
/// [appDatabaseProvider].
@DriftDatabase(tables: [Plans, Subjects, Sessions, SessionSegments, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: _createSchema,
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
      // Apply the shared connection pragmas to every executor, including
      // in-memory test databases that do not go through
      // `configureConnection`. This runs outside a transaction.
      for (final String pragma in connectionPragmas) {
        await customStatement(pragma);
      }
    },
  );

  /// Creates every table and index, seeds the default plan and writes the
  /// schema version marker in a single transaction.
  ///
  /// SQLite DDL is transactional, so a failure at any step (a full disk, a
  /// locked file, an unexpected object) rolls the file back to an empty
  /// database with `user_version` still at 0. The next launch starts clean
  /// instead of tripping over half-created tables or indexes.
  ///
  /// The steps are also idempotent: tables and indexes are created with
  /// `IF NOT EXISTS` and the seed only runs on an empty `plans` table. That
  /// lets the same path repair a database left half-created by an older build.
  Future<void> _createSchema(Migrator m) {
    return transaction(() async {
      for (final TableInfo<Table, Object?> table in allTables) {
        await m.createTable(table);
      }
      for (final Index index in allSchemaEntities.whereType<Index>()) {
        await customStatement(_createIndexIfNotExists(index));
      }
      await _seedDefaultPlan();
      // Drift writes this after onCreate returns; doing it here keeps the
      // version marker inside the same transaction as the schema it describes.
      await customStatement('PRAGMA user_version = $schemaVersion');
    });
  }

  Future<void> _seedDefaultPlan() async {
    // Only a brand-new database gets the default plan. The guard keeps
    // creation idempotent: a retry after a rollback starts empty, while a
    // database created by an older build must not receive a second "General".
    final PlanRow? existing = await (select(plans)..limit(1)).getSingleOrNull();
    if (existing != null) return;

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await into(plans).insert(
      PlansCompanion.insert(
        id: newId(),
        name: defaultPlanName,
        color: defaultPlanColorArgb,
        icon: 'book',
        isArchived: const Value(false),
        isDefault: const Value(true),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }
}

/// Rewrites a generated `CREATE [UNIQUE] INDEX` statement to use
/// `IF NOT EXISTS`.
///
/// Drift emits plain statements such as
/// `CREATE UNIQUE INDEX idx_plans_name_lower_unique ON plans (lower(name))`,
/// which fail with "index ... already exists". Creation can be retried after a
/// failed attempt, so the statement must be safe to run against a database that
/// already has the index.
String _createIndexIfNotExists(Index index) {
  final String statement = index.createStatementsByDialect[SqlDialect.sqlite]!;
  const String marker = 'INDEX ';
  final int at = statement.indexOf(marker);
  if (at < 0) {
    throw StateError('Unexpected index statement: $statement');
  }
  return statement.replaceRange(
    at + marker.length,
    at + marker.length,
    'IF NOT EXISTS ',
  );
}

/// Provides the app-wide [AppDatabase]; overridden with a value in `main()`
/// and in tests.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError(
    'appDatabaseProvider must be overridden with the app database instance',
  ),
);
