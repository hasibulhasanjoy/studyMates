import 'package:drift/drift.dart' hide isNull;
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

  /// Creates a plan and returns its id.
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
            isArchived: Value(archived),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  test('insert and read back plan, subject, session, segments', () async {
    final planId = await seedPlan('Math');
    const now = 1731312000000;

    const subjectId = 's-1';
    await db
        .into(db.subjects)
        .insert(
          SubjectsCompanion.insert(
            id: subjectId,
            planId: planId,
            name: 'Calculus',
            createdAt: now,
            updatedAt: now,
          ),
        );

    const sessionId = 'sess-1';
    await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            id: sessionId,
            planId: planId,
            subjectId: const Value(subjectId),
            startedAt: 1731312000123,
            status: SessionStatus.running,
            source: SessionSource.timer,
            createdAt: now,
            updatedAt: now,
          ),
        );

    await db
        .into(db.sessionSegments)
        .insert(
          SessionSegmentsCompanion.insert(
            id: 'seg-1',
            sessionId: sessionId,
            startAt: 1731312000123,
            endAt: const Value(1731312005000),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.sessionSegments)
        .insert(
          SessionSegmentsCompanion.insert(
            id: 'seg-2',
            sessionId: sessionId,
            startAt: 1731312006000,
            createdAt: now,
            updatedAt: now,
          ),
        );

    final plan = await (db.select(
      db.plans,
    )..where((t) => t.id.equals(planId))).getSingle();
    expect(plan.name, 'Math');
    expect(plan.color, 0xFF000000);
    expect(plan.icon, 'book');
    expect(plan.isArchived, isFalse);
    expect(plan.isDefault, isFalse);
    expect(plan.createdAt, now);
    expect(plan.updatedAt, now);

    final subject = await (db.select(
      db.subjects,
    )..where((t) => t.id.equals(subjectId))).getSingle();
    expect(subject.planId, planId);
    expect(subject.name, 'Calculus');
    expect(subject.color, isNull);
    expect(subject.isArchived, isFalse);
    expect(subject.createdAt, now);
    expect(subject.updatedAt, now);

    final session = await (db.select(
      db.sessions,
    )..where((t) => t.id.equals(sessionId))).getSingle();
    expect(session.planId, planId);
    expect(session.subjectId, subjectId);
    expect(session.startedAt, 1731312000123);
    expect(session.endedAt, isNull);
    expect(session.status, SessionStatus.running);
    expect(session.source, SessionSource.timer);
    expect(session.note, isNull);
    expect(session.needsReview, isFalse);
    expect(session.createdAt, now);
    expect(session.updatedAt, now);

    final segments =
        await (db.select(db.sessionSegments)
              ..where((t) => t.sessionId.equals(sessionId))
              ..orderBy([(t) => OrderingTerm.asc(t.startAt)]))
            .get();
    expect(segments, hasLength(2));
    expect(segments[0].startAt, 1731312000123);
    expect(segments[0].endAt, 1731312005000);
    expect(segments[0].createdAt, now);
    expect(segments[0].updatedAt, now);
    expect(segments[1].startAt, 1731312006000);
    expect(segments[1].endAt, isNull);
    expect(segments[1].createdAt, now);
    expect(segments[1].updatedAt, now);

    // Raw stored strings must be the exact uppercase values.
    final raw = await db
        .customSelect('SELECT status, source FROM sessions')
        .get();
    expect(raw.single.data['status'], 'RUNNING');
    expect(raw.single.data['source'], 'TIMER');
  });

  test('millisecond precision survives a round trip', () async {
    final planId = await seedPlan('Focus');
    const ts = 1731312000123;

    await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            id: 'sess-ms',
            planId: planId,
            startedAt: ts,
            status: SessionStatus.paused,
            source: SessionSource.manual,
            createdAt: ts,
            updatedAt: ts,
          ),
        );
    await db
        .into(db.sessionSegments)
        .insert(
          SessionSegmentsCompanion.insert(
            id: 'seg-ms',
            sessionId: 'sess-ms',
            startAt: ts,
            createdAt: ts,
            updatedAt: ts,
          ),
        );

    final session = await (db.select(
      db.sessions,
    )..where((t) => t.id.equals('sess-ms'))).getSingle();
    final segment = await (db.select(
      db.sessionSegments,
    )..where((t) => t.id.equals('seg-ms'))).getSingle();
    expect(session.startedAt, ts);
    expect(segment.startAt, ts);
  });

  test('boolean defaults are false; nullable columns accept null', () async {
    final planId = await seedPlan('Defaults');

    await db
        .into(db.plans)
        .insert(
          PlansCompanion.insert(
            id: 'p2',
            name: 'NoDefaultsGiven',
            color: 1,
            icon: 'book',
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    final p2 = await (db.select(
      db.plans,
    )..where((t) => t.id.equals('p2'))).getSingle();
    expect(p2.isArchived, isFalse);
    expect(p2.isDefault, isFalse);

    const subjectId = 's-defaults';
    await db
        .into(db.subjects)
        .insert(
          SubjectsCompanion.insert(
            id: subjectId,
            planId: planId,
            name: 'Plain',
            createdAt: 1,
            updatedAt: 1,
          ),
        );
    final subject = await (db.select(
      db.subjects,
    )..where((t) => t.id.equals(subjectId))).getSingle();
    expect(subject.color, isNull);
    expect(subject.isArchived, isFalse);

    await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            id: 'sess-defaults',
            planId: planId,
            startedAt: 5,
            status: SessionStatus.completed,
            source: SessionSource.timer,
            createdAt: 5,
            updatedAt: 5,
          ),
        );
    final session = await (db.select(
      db.sessions,
    )..where((t) => t.id.equals('sess-defaults'))).getSingle();
    expect(session.subjectId, isNull);
    expect(session.endedAt, isNull);
    expect(session.note, isNull);
    expect(session.needsReview, isFalse);
  });
}
