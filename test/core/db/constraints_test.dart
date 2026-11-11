import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart';

import 'db_test_utils.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = openMemoryDb();
    addTearDown(db.close);
  });

  const now = 1731312000000;

  Future<String> project(String name) async {
    final id = 'p-$name';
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
    return id;
  }

  Future<String> subject(String projectId) async {
    const id = 's-1';
    await db
        .into(db.subjects)
        .insert(
          SubjectsCompanion.insert(
            id: id,
            projectId: projectId,
            name: 'Calculus',
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<String> session(String projectId, {String? subjectId}) async {
    const id = 'sess-1';
    await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            id: id,
            projectId: projectId,
            subjectId: Value(subjectId),
            startedAt: now,
            status: SessionStatus.running,
            source: SessionSource.timer,
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> segment(String sessionId, {int? endAt}) async {
    await db
        .into(db.sessionSegments)
        .insert(
          SessionSegmentsCompanion.insert(
            id: 'seg-$sessionId-$endAt',
            sessionId: sessionId,
            startAt: now,
            endAt: Value(endAt),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  test('RESTRICT: deleting project with sessions is rejected', () async {
    final pid = await project('PSess');
    await session(pid);
    await expectLater(
      (db.delete(db.projects)..where((t) => t.id.equals(pid))).go(),
      throwsA(isA<Exception>()),
    );
    expect(
      await (db.select(db.projects)..where((t) => t.id.equals(pid))).get(),
      isNotEmpty,
    );
  });

  test('RESTRICT: deleting project with subjects is rejected', () async {
    final pid = await project('PSubj');
    await subject(pid);
    await expectLater(
      (db.delete(db.projects)..where((t) => t.id.equals(pid))).go(),
      throwsA(isA<Exception>()),
    );
  });

  test(
    'RESTRICT: deleting subject referenced by session is rejected',
    () async {
      final pid = await project('PSubjSess');
      final sid = await subject(pid);
      await session(pid, subjectId: sid);
      await expectLater(
        (db.delete(db.subjects)..where((t) => t.id.equals(sid))).go(),
        throwsA(isA<Exception>()),
      );
    },
  );

  test(
    'RESTRICT: deleting project with no sessions and no subjects succeeds',
    () async {
      final pid = await project('PAlone');
      await (db.delete(db.projects)..where((t) => t.id.equals(pid))).go();
      expect(
        await (db.select(db.projects)..where((t) => t.id.equals(pid))).get(),
        isEmpty,
      );
    },
  );

  test('CASCADE: deleting session deletes its segments', () async {
    final pid = await project('PSessDel');
    final sid = await session(pid);
    await segment(sid);
    await segment(sid, endAt: 10);

    await (db.delete(db.sessions)..where((t) => t.id.equals(sid))).go();
    final remaining = await (db.select(
      db.sessionSegments,
    )..where((t) => t.sessionId.equals(sid))).get();
    expect(remaining, isEmpty);
  });

  test('Foreign keys really on: bad project_id fails', () async {
    await expectLater(
      db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              id: 'bad-sess',
              projectId: 'nonexistent',
              startedAt: now,
              status: SessionStatus.running,
              source: SessionSource.timer,
              createdAt: now,
              updatedAt: now,
            ),
          ),
      throwsA(isA<Exception>()),
    );
  });

  test('PRAGMA foreign_keys returns 1', () async {
    final result = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(result.data['foreign_keys'], 1);
  });
}
