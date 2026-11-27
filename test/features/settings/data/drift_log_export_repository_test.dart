@Timeout(Duration(seconds: 30))
library;

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/features/settings/data/drift_log_export_repository.dart';
import 'package:studymates/features/settings/domain/log_export_item.dart';
import 'package:studymates/features/settings/domain/log_export_repository.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

import '../../../support/session_seed.dart';

const int base = 1700000000000;
const int minute = 60000;

void main() {
  late AppDatabase db;
  late LogExportRepository repository;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.doWhenOpened((_) async {});
    repository = DriftLogExportRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('an empty database returns no rows', () async {
    final List<LogExportItem> items = await repository.loadAllCompleted();
    expect(items, isEmpty);
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('returns only COMPLETED sessions with current names', () async {
    await seedPlan(db, id: 'p1', name: 'BCS');
    await seedPlan(db, id: 'p2', name: 'Old');
    await (db.update(db.plans)..where((Plans p) => p.id.equals('p2'))).write(
      const PlansCompanion(isArchived: Value<bool>(true)),
    );
    await seedSubject(db, id: 'sub1', planId: 'p1', name: 'English');
    await seedSubject(db, id: 'sub2', planId: 'p1', name: 'Retired');
    await (db.update(db.subjects)
          ..where((Subjects s) => s.id.equals('sub2')))
        .write(const SubjectsCompanion(isArchived: Value<bool>(true)));

    // Segments are inserted out of order on purpose; the repository sorts
    // them. The archived subject's name is still exported.
    await seedSession(
      db,
      id: 'c1',
      planId: 'p1',
      subjectId: 'sub1',
      startedAt: base + 10 * minute,
      endedAt: base + 30 * minute,
      note: 'Chapter 3',
      needsReview: true,
      segments: <(int, int?)>[
        (base + 20 * minute, base + 30 * minute),
        (base + 10 * minute, base + 15 * minute),
      ],
    );
    await seedSession(
      db,
      id: 'c2',
      planId: 'p2',
      startedAt: base,
      endedAt: base + 5 * minute,
      source: dbconv.SessionSource.manual,
      segments: <(int, int?)>[(base, base + 5 * minute)],
    );
    await seedSession(
      db,
      id: 'running',
      planId: 'p1',
      startedAt: base + 40 * minute,
      status: dbconv.SessionStatus.running,
      segments: <(int, int?)>[(base + 40 * minute, null)],
    );
    await seedSession(
      db,
      id: 'paused',
      planId: 'p1',
      startedAt: base + 50 * minute,
      status: dbconv.SessionStatus.paused,
      segments: <(int, int?)>[
        (base + 50 * minute, base + 55 * minute),
      ],
    );

    final List<LogExportItem> items = await repository.loadAllCompleted();

    expect(
      items.map((LogExportItem item) => item.session.id).toList(),
      <String>['c2', 'c1'],
    );
    expect(items[0].planName, 'Old');
    expect(items[0].subjectName, isNull);
    expect(items[1].planName, 'BCS');
    expect(items[1].subjectName, 'English');
    expect(items[1].session.note, 'Chapter 3');
    expect(items[1].session.needsReview, isTrue);
    expect(items[1].session.source, SessionSource.timer);
    expect(items[0].session.source, SessionSource.manual);
    expect(items[1].session.startedAt, base + 10 * minute);
    expect(items[1].session.endedAt, base + 30 * minute);
    expect(
      items[1].session.segments
          .map((Segment segment) => segment.startAt)
          .toList(),
      <int>[base + 10 * minute, base + 20 * minute],
    );
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('a renamed plan is reflected on the next call', () async {
    await seedPlan(db, id: 'p1', name: 'BCS');
    await seedSession(
      db,
      id: 'c1',
      planId: 'p1',
      startedAt: base,
      endedAt: base + minute,
      segments: <(int, int?)>[(base, base + minute)],
    );

    expect((await repository.loadAllCompleted()).single.planName, 'BCS');

    await (db.update(db.plans)..where((Plans p) => p.id.equals('p1'))).write(
      const PlansCompanion(name: Value<String>('BCS 2027')),
    );

    expect(
      (await repository.loadAllCompleted()).single.planName,
      'BCS 2027',
    );
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('loads 300 sessions with three segments each in one call', () async {
    await seedPlan(db, id: 'p1', name: 'BCS');
    const int count = 300;

    await db.batch((Batch batch) {
      batch.insertAll(db.sessions, <SessionsCompanion>[
        for (int i = 0; i < count; i++)
          SessionsCompanion.insert(
            id: 's$i',
            planId: 'p1',
            startedAt: base + i * 10 * minute,
            endedAt: Value<int>(base + i * 10 * minute + 3 * minute),
            status: dbconv.SessionStatus.completed,
            source: dbconv.SessionSource.timer,
            createdAt: base,
            updatedAt: base,
          ),
      ]);
      batch.insertAll(db.sessionSegments, <SessionSegmentsCompanion>[
        for (int i = 0; i < count; i++)
          for (int j = 0; j < 3; j++)
            SessionSegmentsCompanion.insert(
              id: 's$i-g$j',
              sessionId: 's$i',
              startAt: base + i * 10 * minute + j * minute,
              endAt: Value<int>(
                base + i * 10 * minute + (j + 1) * minute,
              ),
              createdAt: base,
              updatedAt: base,
            ),
      ]);
    });

    final List<LogExportItem> items = await repository.loadAllCompleted();

    expect(items, hasLength(count));
    expect(items.first.session.id, 's0');
    expect(items.last.session.id, 's299');
    expect(items.first.session.segments, hasLength(3));
    expect(items.last.session.segments, hasLength(3));
    expect(items.last.session.startedAt, base + 299 * 10 * minute);
  }, timeout: const Timeout(Duration(seconds: 10)));
}
