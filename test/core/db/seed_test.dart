import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/theme/tokens.dart';

import 'db_test_utils.dart';

void main() {
  test('fresh database seeds exactly one default General project', () async {
    final db = openMemoryDb();
    addTearDown(db.close);

    final projects = await db.select(db.projects).get();
    expect(projects, hasLength(1));

    final p = projects.single;
    expect(p.name, 'General');
    expect(p.isDefault, isTrue);
    expect(p.isArchived, isFalse);
    expect(p.color, 0xFF5B5BD6);
    expect(p.icon, 'book');
    expect(p.createdAt, greaterThan(0));
    expect(p.updatedAt, greaterThan(0));
    expect(p.id, isNotEmpty);
  });

  test('seed is not duplicated on reopen', () async {
    final dir = await Directory.systemTemp.createTemp('studymates_t04');
    final file = File('${dir.path}${Platform.pathSeparator}test.db');
    final db2 = AppDatabase(NativeDatabase(file));
    try {
      final db1 = AppDatabase(NativeDatabase(file));
      await db1.doWhenOpened((executor) async {});
      await db1.close();

      final generals = await (db2.select(db2.projects)
            ..where((t) => t.name.equals('General')))
          .get();
      expect(generals, hasLength(1));
      expect(generals.first.isDefault, isTrue);
    } finally {
      // Close before deleting: open handles block deletion on Windows
      // (-wal / -shm files included).
      await db2.close();
      try {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      }
    }
  });

  test('schemaVersion is 1', () {
    final db = openMemoryDb();
    addTearDown(db.close);
    expect(db.schemaVersion, 1);
  });

  test('defaultProjectColorArgb equals the Indigo theme token', () {
    expect(defaultProjectColorArgb, kSubjectIndigo.toARGB32());
  });
}
