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
    onCreate: (m) async {
      await m.createAll();
      await _seedDefaultPlan();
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
      // Apply the shared connection pragmas to every executor, including
      // in-memory test databases that do not go through
      // `configureConnection`. This runs outside a transaction.
      for (final String pragma in connectionPragmas) {
        await customStatement(pragma);
      }
    },
  );

  Future<void> _seedDefaultPlan() async {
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

/// Provides the app-wide [AppDatabase]; overridden with a value in `main()`
/// and in tests.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError(
    'appDatabaseProvider must be overridden with the app database instance',
  ),
);
