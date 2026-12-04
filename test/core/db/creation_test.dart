import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:studymate/core/db/app_database.dart';

/// Creation must be all-or-nothing: every table, index, the default plan and
/// the `user_version` marker commit together, and a failed attempt leaves the
/// file exactly as it was so the next launch can retry.
void main() {
  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('studymate_creation');
    file = File('${dir.path}${Platform.pathSeparator}test.db');
  });

  tearDown(() async {
    // A failed assertion can leave a connection open; retry briefly so the
    // temp directory still goes away on Windows.
    for (int attempt = 0; attempt < 5; attempt++) {
      if (!dir.existsSync()) return;
      try {
        dir.deleteSync(recursive: true);
        return;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  AppDatabase open() => AppDatabase(NativeDatabase(file));

  Future<List<String>> tableNames(AppDatabase db) async {
    final List<QueryRow> rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite_%' ORDER BY name",
        )
        .get();
    return rows.map((QueryRow row) => row.read<String>('name')).toList();
  }

  Future<int> schemaVersion(AppDatabase db) async {
    final QueryRow row = await db
        .customSelect('PRAGMA user_version')
        .getSingle();
    return row.data.values.first! as int;
  }

  Future<List<String>> indexNames(AppDatabase db) async {
    final List<QueryRow> rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          'AND sql IS NOT NULL ORDER BY name',
        )
        .get();
    return rows.map((QueryRow row) => row.read<String>('name')).toList();
  }

  test(
    'creates the schema, the seed and the version marker in one pass',
    () async {
      final AppDatabase db = open();
      await db.doWhenOpened((_) async {});

      expect(await tableNames(db), <String>[
        'plans',
        'session_segments',
        'sessions',
        'settings',
        'subjects',
      ]);
      expect(await indexNames(db), hasLength(6));
      expect(await schemaVersion(db), db.schemaVersion);

      final List<PlanRow> plans = await db.select(db.plans).get();
      expect(plans, hasLength(1));
      expect(plans.single.isDefault, isTrue);

      await db.close();
    },
  );

  test('a failed creation rolls back every object', () async {
    // A conflicting object makes index creation fail after all tables were
    // created: `lower(name)` cannot be indexed on this old `plans` table.
    sqlite.Database raw = sqlite.sqlite3.open(file.path);
    raw.execute('CREATE TABLE plans (id TEXT);');
    raw.close();

    final AppDatabase db = open();
    await expectLater(
      db.doWhenOpened((_) async {}),
      throwsA(isA<sqlite.SqliteException>()),
    );
    await db.close();

    raw = sqlite.sqlite3.open(file.path);
    final List<String> tables = raw
        .select(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite_%' ORDER BY name",
        )
        .map((sqlite.Row row) => row['name'] as String)
        .toList();
    final List<String> indexes = raw
        .select(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          'AND sql IS NOT NULL',
        )
        .map((sqlite.Row row) => row['name'] as String)
        .toList();
    final int version =
        raw.select('PRAGMA user_version').first.values.first! as int;
    raw.execute('DROP TABLE plans;');
    raw.close();

    expect(tables, <String>[
      'plans',
    ], reason: 'nothing created by the failed attempt may survive');
    expect(indexes, isEmpty);
    expect(version, 0, reason: 'the version marker must roll back too');

    // Once the cause is gone, the same code path completes normally.
    final AppDatabase retry = open();
    await retry.doWhenOpened((_) async {});
    expect(await tableNames(retry), hasLength(5));
    expect(await indexNames(retry), hasLength(6));
    expect(await schemaVersion(retry), 1);
    expect(await retry.select(retry.plans).get(), hasLength(1));
    await retry.close();
  });

  test('repairs a full schema whose version marker was lost', () async {
    final AppDatabase first = open();
    await first.doWhenOpened((_) async {});
    await first.close();

    final sqlite.Database raw = sqlite.sqlite3.open(file.path);
    raw.execute('PRAGMA user_version = 0;');
    raw.close();

    final AppDatabase repaired = open();
    await repaired.doWhenOpened((_) async {});

    expect(await tableNames(repaired), hasLength(5));
    expect(await indexNames(repaired), hasLength(6));
    expect(await schemaVersion(repaired), 1);

    final List<PlanRow> plans = await repaired.select(repaired.plans).get();
    expect(plans, hasLength(1), reason: 'the seed must not run twice');
    expect(plans.single.isDefault, isTrue);

    await repaired.close();
  });
}
