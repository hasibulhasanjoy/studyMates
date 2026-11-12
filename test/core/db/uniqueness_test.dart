import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';

import 'db_test_utils.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = openMemoryDb();
    addTearDown(db.close);
  });

  Future<String> seedPlan(String name, {bool archived = false}) async {
    final id = 'p-$name';
    const now = 1731312000000;
    await db
        .into(db.plans)
        .insert(
          PlansCompanion.insert(
            id: id,
            name: name,
            color: 0xFF000000,
            icon: 'book',
            createdAt: now,
            updatedAt: now,
          ),
        );
    if (archived) {
      await (db.update(db.plans)..where((t) => t.id.equals(id))).write(
        PlansCompanion(isArchived: const Value(true)),
      );
    }
    return id;
  }

  test('plan names differing only by case are rejected', () async {
    await seedPlan('BCS');
    await expectLater(seedPlan('bcs'), throwsA(isA<Exception>()));
  });

  test('subject uniqueness is per plan and case-insensitive', () async {
    final planA = await seedPlan('A');
    final planB = await seedPlan('B');
    const now = 1;

    Future<void> insertSubject(String id, String planId, String name) {
      return db
          .into(db.subjects)
          .insert(
            SubjectsCompanion.insert(
              id: id,
              planId: planId,
              name: name,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }

    await insertSubject('s1', planA, 'Physics');
    // Same name, different case, same plan -> rejected.
    await expectLater(
      insertSubject('s2', planA, 'physics'),
      throwsA(isA<Exception>()),
    );
    // Same name in a different plan -> allowed.
    await insertSubject('s3', planB, 'Physics');
  });

  test('uniqueness includes archived rows', () async {
    await seedPlan('History', archived: true);
    await expectLater(seedPlan('history'), throwsA(isA<Exception>()));
  });
}
