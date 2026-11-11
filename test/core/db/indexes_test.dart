import 'package:flutter_test/flutter_test.dart';

import 'db_test_utils.dart';

void main() {
  test('all required indexes exist', () async {
    final db = openMemoryDb();
    addTearDown(db.close);

    final rows = await indexRows(db);

    // Build a map from table name to list of index names.
    final indexesByKey = <String, List<String>>{};
    for (final row in rows) {
      final name = row.data['name'] as String;
      final tbl = (row.data['tbl_name'] as String).toLowerCase();
      indexesByKey.putIfAbsent(tbl, () => []).add(name);
    }

    void checkIndex(String table, String pattern) {
      final names = indexesByKey[table] ?? [];
      final has = names.any((n) => n.contains(pattern));
      expect(
        has,
        isTrue,
        reason:
            "Missing index on '$table' matching '$pattern'. "
            'Found: $names',
      );
    }

    checkIndex('projects', 'lower_unique');
    checkIndex('subjects', 'lower_unique');
    checkIndex('sessions', 'started_at');
    checkIndex('sessions', 'status');
    checkIndex('session_segments', 'session_start');
    checkIndex('session_segments', 'start_at');
  });
}
