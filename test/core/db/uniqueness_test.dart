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

  Future<String> seedProject(String name, {bool archived = false}) async {
    final id = 'p-$name';
    const now = 1731312000000;
    await db
        .into(db.projects)
        .insert(
          ProjectsCompanion.insert(
            id: id,
            name: name,
            color: 0xFF000000,
            icon: 'book',
            createdAt: now,
            updatedAt: now,
          ),
        );
    if (archived) {
      await (db.update(db.projects)..where((t) => t.id.equals(id))).write(
        ProjectsCompanion(isArchived: const Value(true)),
      );
    }
    return id;
  }

  test('project names differing only by case are rejected', () async {
    await seedProject('BCS');
    await expectLater(seedProject('bcs'), throwsA(isA<Exception>()));
  });

  test('subject uniqueness is per project and case-insensitive', () async {
    final projectA = await seedProject('A');
    final projectB = await seedProject('B');
    const now = 1;

    Future<void> insertSubject(String id, String projectId, String name) {
      return db
          .into(db.subjects)
          .insert(
            SubjectsCompanion.insert(
              id: id,
              projectId: projectId,
              name: name,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }

    await insertSubject('s1', projectA, 'Physics');
    // Same name, different case, same project -> rejected.
    await expectLater(
      insertSubject('s2', projectA, 'physics'),
      throwsA(isA<Exception>()),
    );
    // Same name in a different project -> allowed.
    await insertSubject('s3', projectB, 'Physics');
  });

  test('uniqueness includes archived rows', () async {
    await seedProject('History', archived: true);
    await expectLater(seedProject('history'), throwsA(isA<Exception>()));
  });
}
