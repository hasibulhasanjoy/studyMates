import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';

void main() {
  test('file database has WAL mode and busy_timeout of 5000', () async {
    final dir = await Directory.systemTemp.createTemp('studymates_conn');
    final dbPath = '${dir.path}${Platform.pathSeparator}conn_test.db';
    final db = AppDatabase(NativeDatabase(File(dbPath),
        setup: configureConnection));
    try {
      await db.doWhenOpened((_) async {});

      final journal = await db
          .customSelect('PRAGMA journal_mode')
          .getSingle();
      expect(
        journal.data.values.first.toString().toLowerCase(),
        'wal',
      );

      final timeout = await db
          .customSelect('PRAGMA busy_timeout')
          .getSingle();
      expect(timeout.data.values.first, 5000);
    } finally {
      await db.close();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        dir.deleteSync(recursive: true);
      }
    }
  });
}
