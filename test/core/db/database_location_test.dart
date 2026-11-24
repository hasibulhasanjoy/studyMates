import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/database_location.dart';

/// Deletes [dir] with one retry: open sqlite handles block deletion on Windows
/// for a short moment after close.
Future<void> deleteTempDir(Directory dir) async {
  try {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  } on FileSystemException {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

Future<String> pragmaValue(AppDatabase db, String pragma) async {
  final row = await db.customSelect(pragma).getSingle();
  return row.data.values.first.toString();
}

void main() {
  setUpAll(() {
    // Several tests below open two AppDatabase instances on one file.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('resolveDatabaseFile', () {
    test(
      'resolves the drift file name in the injected documents directory',
      () async {
        final dir = await Directory.systemTemp.createTemp(
          'studymates_location',
        );
        try {
          final file = await resolveDatabaseFile(
            documentsDirectory: () async => dir,
          );
          expect(
            file.path,
            '${dir.path}${Platform.pathSeparator}$appDatabaseFileName',
          );
          expect(file.path.endsWith('studymates.sqlite'), isTrue);
          expect(file.path, endsWith('$appDatabaseName.sqlite'));
        } finally {
          await deleteTempDir(dir);
        }
      },
    );
  });

  group('connection pragmas', () {
    late Directory dir;
    late File file;
    late AppDatabase db;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('studymates_pragmas');
      file = File('${dir.path}${Platform.pathSeparator}test.sqlite');
      db = AppDatabase(openBackgroundExecutor(file));
      await db.doWhenOpened((_) async {});
    });

    tearDown(() async {
      await db.close();
      await deleteTempDir(dir);
    });

    test('WAL, foreign_keys and busy_timeout are active', () async {
      expect(await pragmaValue(db, 'PRAGMA journal_mode'), 'wal');
      expect(await pragmaValue(db, 'PRAGMA foreign_keys'), '1');
      expect(await pragmaValue(db, 'PRAGMA busy_timeout'), '5000');
    });

    test('a second connection sees committed data from the first', () async {
      final second = AppDatabase(openBackgroundExecutor(file));
      addTearDown(second.close);
      await second.doWhenOpened((_) async {});

      await db
          .into(db.plans)
          .insert(
            PlansCompanion.insert(
              id: 'second-connection-plan',
              name: 'Second connection',
              color: 0xFF000000,
              icon: 'book',
              createdAt: 1,
              updatedAt: 1,
            ),
          );

      final row = await (second.select(
        second.plans,
      )..where((p) => p.id.equals('second-connection-plan'))).getSingle();
      expect(row.name, 'Second connection');
    });
  });
}
