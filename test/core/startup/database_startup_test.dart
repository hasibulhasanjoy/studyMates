import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/core/db/app_database.dart';
import 'package:studymate/core/startup/database_startup.dart';

void main() {
  test('opens the database and returns it ready to use', () async {
    final AppDatabase? db = await openDatabaseForStartup(
      open: () => AppDatabase(NativeDatabase.memory()),
    );
    expect(db, isNotNull);
    addTearDown(db!.close);

    expect(await db.select(db.plans).get(), hasLength(1));
  });

  test('returns null and closes the connection when opening fails', () async {
    final Directory dir = Directory.systemTemp.createTempSync(
      'studymate_startup',
    );
    final File file = File('${dir.path}${Platform.pathSeparator}broken.db');
    file.writeAsBytesSync(List<int>.filled(512, 0x41));

    final AppDatabase? db = await openDatabaseForStartup(
      open: () => AppDatabase(NativeDatabase(file)),
    );

    expect(db, isNull);

    // The connection must be closed, or the file cannot be deleted on
    // Windows and the next launch would still hold the broken handle.
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      dir.deleteSync(recursive: true);
    }
    expect(dir.existsSync(), isFalse);
  });

  test('returns null when the connection cannot even be created', () async {
    final AppDatabase? db = await openDatabaseForStartup(
      open: () => throw StateError('no documents directory'),
    );

    expect(db, isNull);
  });
}
