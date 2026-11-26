@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/features/logs/data/drift_log_repository.dart';
import 'package:studymates/features/logs/domain/log_repository.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/timer/domain/segment.dart';

import '../../../support/test_timeouts.dart' as timeouts;

int utcMs(int month, int day, int hour, int minute) =>
    DateTime.utc(2026, month, day, hour, minute).millisecondsSinceEpoch;

Future<String> generalPlanId(AppDatabase db) async {
  final PlanRow row = await (db.select(
    db.plans,
  )..where((Plans p) => p.isDefault.equals(true))).getSingle();
  return row.id;
}

Future<void> insertPlan(
  AppDatabase db, {
  required String id,
  required String name,
  int color = 0xFF5B5BD6,
  bool archived = false,
}) async {
  await db
      .into(db.plans)
      .insert(
        PlansCompanion.insert(
          id: id,
          name: name,
          color: color,
          icon: 'book',
          isArchived: Value(archived),
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

Future<void> insertSubject(
  AppDatabase db, {
  required String id,
  required String planId,
  required String name,
  int? color,
  bool archived = false,
}) async {
  await db
      .into(db.subjects)
      .insert(
        SubjectsCompanion.insert(
          id: id,
          planId: planId,
          name: name,
          color: Value<int?>(color),
          isArchived: Value(archived),
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

/// Inserts one session and its segments in a single transaction.
Future<void> insertSession(
  AppDatabase db, {
  required String id,
  required String planId,
  String? subjectId,
  required int startedAt,
  int? endedAt,
  dbconv.SessionStatus status = dbconv.SessionStatus.completed,
  dbconv.SessionSource source = dbconv.SessionSource.timer,
  bool needsReview = false,
  List<(int start, int? end)> segments = const [],
}) async {
  await db.transaction(() async {
    await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            id: id,
            planId: planId,
            subjectId: Value<String?>(subjectId),
            startedAt: startedAt,
            endedAt: Value<int?>(endedAt),
            status: status,
            source: source,
            needsReview: Value(needsReview),
            createdAt: startedAt,
            updatedAt: startedAt,
          ),
        );
    for (int i = 0; i < segments.length; i++) {
      final (int start, int? end) = segments[i];
      await db
          .into(db.sessionSegments)
          .insert(
            SessionSegmentsCompanion.insert(
              id: '$id-seg-$i',
              sessionId: id,
              startAt: start,
              endAt: Value<int?>(end),
              createdAt: startedAt,
              updatedAt: startedAt,
            ),
          );
    }
  });
}

typedef PageStream = ({LogPage page, StreamIterator<LogPage> iterator});

/// The first page of a fresh stream, with the iterator cancelled on teardown.
Future<PageStream> firstPage(
  LogRepository repo, {
  required int limit,
  SessionCriteria criteria = SessionCriteria.none,
}) async {
  final StreamIterator<LogPage> iterator = StreamIterator<LogPage>(
    repo.watchLogPage(limit: limit, criteria: criteria),
  );
  addTearDown(iterator.cancel);
  await timeouts.within(iterator.moveNext());
  return (page: iterator.current, iterator: iterator);
}

void main() {
  group('T-19 DriftLogRepository', () {
    late AppDatabase db;
    late DriftLogRepository repo;
    late String general;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      repo = DriftLogRepository(db);
      // Opening the database runs the seed migration (General plan).
      general = await generalPlanId(db);
    });

    test('an empty database has no rows and no more pages', () async {
      final PageStream result = await firstPage(repo, limit: 50);

      expect(result.page.items, isEmpty);
      expect(result.page.hasMore, isFalse);
    });

    test('rows are newest first, completed and running sessions included, '
        'segments ordered by start', () async {
      await insertSession(
        db,
        id: 'older',
        planId: general,
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [
          (utcMs(11, 10, 8, 0), utcMs(11, 10, 8, 30)),
          (utcMs(11, 10, 8, 45), utcMs(11, 10, 9, 0)),
        ],
      );
      await insertSession(
        db,
        id: 'running',
        planId: general,
        startedAt: utcMs(11, 11, 8, 0),
        status: dbconv.SessionStatus.running,
        segments: [(utcMs(11, 11, 8, 0), null)],
      );

      final PageStream result = await firstPage(repo, limit: 50);
      final LogPage page = result.page;

      expect(page.items.map((LogSessionItem i) => i.id).toList(), [
        'running',
        'older',
      ]);
      expect(page.hasMore, isFalse);
      expect(page.items[0].isIncomplete, isTrue);
      expect(page.items[1].isIncomplete, isFalse);
      expect(page.items[1].segments.map((Segment s) => s.startAt).toList(), [
        utcMs(11, 10, 8, 0),
        utcMs(11, 10, 8, 45),
      ]);
    });

    test('paging fetches one lookahead row and reports hasMore', () async {
      for (int i = 0; i < 5; i++) {
        final int start = utcMs(11, 10 + i, 8, 0);
        final int end = start + const Duration(minutes: 30).inMilliseconds;
        await insertSession(
          db,
          id: 's$i',
          planId: general,
          startedAt: start,
          endedAt: end,
          segments: [(start, end)],
        );
      }

      final PageStream limit2 = await firstPage(repo, limit: 2);
      expect(limit2.page.items, hasLength(3));
      expect(limit2.page.hasMore, isTrue);
      await limit2.iterator.cancel();

      final PageStream limit4 = await firstPage(repo, limit: 4);
      expect(limit4.page.items, hasLength(5));
      expect(limit4.page.hasMore, isTrue);
      await limit4.iterator.cancel();

      final PageStream limit5 = await firstPage(repo, limit: 5);
      expect(limit5.page.items, hasLength(5));
      expect(limit5.page.hasMore, isFalse);
      await limit5.iterator.cancel();

      final PageStream limit10 = await firstPage(repo, limit: 10);
      expect(limit10.page.items, hasLength(5));
      expect(limit10.page.hasMore, isFalse);
    });

    test('plan color is carried and a null subject stays null', () async {
      await insertPlan(db, id: 'teal', name: 'Teal plan', color: 0xFF2BB5A0);
      await insertSession(
        db,
        id: 'no-subject',
        planId: 'teal',
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [(utcMs(11, 10, 8, 0), utcMs(11, 10, 9, 0))],
      );

      final PageStream result = await firstPage(repo, limit: 50);
      final LogSessionItem item = result.page.items.single;

      expect(item.planName, 'Teal plan');
      expect(item.planColorArgb, 0xFF2BB5A0);
      expect(item.subjectName, isNull);
      expect(item.subjectColorArgb, isNull);
    });

    test('a subject color override arrives next to the plan color', () async {
      await insertPlan(db, id: 'plan-a', name: 'Plan A', color: 0xFF2BB5A0);
      await insertSubject(
        db,
        id: 'sub-a',
        planId: 'plan-a',
        name: 'English',
        color: 0xFFF2705E,
      );
      await insertSession(
        db,
        id: 'with-subject',
        planId: 'plan-a',
        subjectId: 'sub-a',
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [(utcMs(11, 10, 8, 0), utcMs(11, 10, 9, 0))],
      );

      final PageStream result = await firstPage(repo, limit: 50);
      final LogSessionItem item = result.page.items.single;

      expect(item.subjectName, 'English');
      expect(item.subjectColorArgb, 0xFFF2705E);
      expect(item.planColorArgb, 0xFF2BB5A0);
    });

    test('archived plans and subjects still return their sessions', () async {
      await insertPlan(
        db,
        id: 'archived-plan',
        name: 'Old plan',
        archived: true,
      );
      await insertSubject(
        db,
        id: 'archived-subject',
        planId: 'archived-plan',
        name: 'Old subject',
        archived: true,
      );
      await insertSession(
        db,
        id: 'archived-session',
        planId: 'archived-plan',
        subjectId: 'archived-subject',
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [(utcMs(11, 10, 8, 0), utcMs(11, 10, 9, 0))],
      );

      final PageStream result = await firstPage(repo, limit: 50);
      final LogSessionItem item = result.page.items.single;

      expect(item.planName, 'Old plan');
      expect(item.subjectName, 'Old subject');
    });

    test('inserting a session re-emits the page', () async {
      final PageStream result = await firstPage(repo, limit: 50);
      expect(result.page.items, isEmpty);

      await insertSession(
        db,
        id: 'new-session',
        planId: general,
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [(utcMs(11, 10, 8, 0), utcMs(11, 10, 9, 0))],
      );

      final LogPage page = await timeouts.nextWhere(
        result.iterator,
        (LogPage p) => p.items.isNotEmpty,
      );
      expect(page.items.single.id, 'new-session');
    });

    test('renaming the plan re-emits with the new name', () async {
      await insertSession(
        db,
        id: 's1',
        planId: general,
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [(utcMs(11, 10, 8, 0), utcMs(11, 10, 9, 0))],
      );
      final PageStream result = await firstPage(repo, limit: 50);
      expect(result.page.items.single.planName, 'General');

      await (db.update(db.plans)..where((Plans p) => p.id.equals(general)))
          .write(const PlansCompanion(name: Value('Renamed')));

      final LogPage page = await timeouts.nextWhere(
        result.iterator,
        (LogPage p) => p.items.single.planName == 'Renamed',
      );
      expect(page.items.single.planName, 'Renamed');
    });

    test('renaming the subject re-emits with the new name', () async {
      await insertSubject(db, id: 'sub-1', planId: general, name: 'English');
      await insertSession(
        db,
        id: 's1',
        planId: general,
        subjectId: 'sub-1',
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [(utcMs(11, 10, 8, 0), utcMs(11, 10, 9, 0))],
      );
      final PageStream result = await firstPage(repo, limit: 50);
      expect(result.page.items.single.subjectName, 'English');

      await (db.update(db.subjects)
            ..where((Subjects s) => s.id.equals('sub-1')))
          .write(const SubjectsCompanion(name: Value('English II')));

      final LogPage page = await timeouts.nextWhere(
        result.iterator,
        (LogPage p) => p.items.single.subjectName == 'English II',
      );
      expect(page.items.single.subjectName, 'English II');
    });

    test('updating only a segment end re-emits the new duration', () async {
      await insertSession(
        db,
        id: 's1',
        planId: general,
        startedAt: utcMs(11, 10, 8, 0),
        status: dbconv.SessionStatus.running,
        segments: [(utcMs(11, 10, 8, 0), null)],
      );
      final PageStream result = await firstPage(repo, limit: 50);
      expect(result.page.items.single.activeDuration, Duration.zero);

      await (db.update(
        db.sessionSegments,
      )..where((SessionSegments s) => s.id.equals('s1-seg-0'))).write(
        SessionSegmentsCompanion(endAt: Value<int?>(utcMs(11, 10, 9, 0))),
      );

      final LogPage page = await timeouts.nextWhere(
        result.iterator,
        (LogPage p) =>
            p.items.single.segments.single.endAt == utcMs(11, 10, 9, 0),
      );
      expect(page.items.single.activeDuration, const Duration(hours: 1));
    });

    test('deleting a session re-emits without it (segments cascade)', () async {
      await insertSession(
        db,
        id: 's1',
        planId: general,
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [(utcMs(11, 10, 8, 0), utcMs(11, 10, 9, 0))],
      );
      final PageStream result = await firstPage(repo, limit: 50);
      expect(result.page.items, hasLength(1));

      await (db.delete(
        db.sessions,
      )..where((Sessions s) => s.id.equals('s1'))).go();

      final LogPage page = await timeouts.nextWhere(
        result.iterator,
        (LogPage p) => p.items.isEmpty,
      );
      expect(page.items, isEmpty);
      expect(await db.select(db.sessionSegments).get(), isEmpty);
    });

    test('two quick successive writes settle on the final state', () async {
      await insertSession(
        db,
        id: 's1',
        planId: general,
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [(utcMs(11, 10, 8, 0), utcMs(11, 10, 9, 0))],
      );
      final List<LogPage> recorded = <LogPage>[];
      final StreamIterator<LogPage> iterator = StreamIterator<LogPage>(
        repo.watchLogPage(limit: 50).map((LogPage page) {
          recorded.add(page);
          return page;
        }),
      );
      addTearDown(iterator.cancel);
      await timeouts.within(iterator.moveNext());
      expect(recorded.last.items.single.planName, 'General');

      await (db.update(db.plans)..where((Plans p) => p.id.equals(general)))
          .write(const PlansCompanion(name: Value('First')));
      await (db.update(db.plans)..where((Plans p) => p.id.equals(general)))
          .write(const PlansCompanion(name: Value('Second')));

      await timeouts.nextWhere(
        iterator,
        (LogPage p) => p.items.single.planName == 'Second',
      );
      expect(recorded.last.items.single.planName, 'Second');
    });
  });

  group('T-33 DriftLogRepository criteria', () {
    late AppDatabase db;
    late DriftLogRepository repo;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      repo = DriftLogRepository(db);
      await insertPlan(db, id: 'bcs', name: 'BCS');
      await insertPlan(db, id: 'ielts', name: 'IELTS');
      await insertSubject(
        db,
        id: 'bcs-english',
        planId: 'bcs',
        name: 'English',
      );
      await insertSubject(
        db,
        id: 'ielts-english',
        planId: 'ielts',
        name: 'English',
      );
    });

    Future<void> seed() async {
      // BCS > English, Mon 09:00.
      await insertSession(
        db,
        id: 'bcs-english-mon',
        planId: 'bcs',
        subjectId: 'bcs-english',
        startedAt: utcMs(11, 9, 9, 0),
        endedAt: utcMs(11, 9, 10, 0),
        segments: [(utcMs(11, 9, 9, 0), utcMs(11, 9, 10, 0))],
      );
      // IELTS > English, Mon 11:00.
      await insertSession(
        db,
        id: 'ielts-english-mon',
        planId: 'ielts',
        subjectId: 'ielts-english',
        startedAt: utcMs(11, 9, 11, 0),
        endedAt: utcMs(11, 9, 12, 0),
        segments: [(utcMs(11, 9, 11, 0), utcMs(11, 9, 12, 0))],
      );
      // BCS with no subject, Tue 08:00.
      await insertSession(
        db,
        id: 'bcs-no-subject-tue',
        planId: 'bcs',
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [(utcMs(11, 10, 8, 0), utcMs(11, 10, 9, 0))],
      );
      // IELTS > English, Tue 10:00.
      await insertSession(
        db,
        id: 'ielts-english-tue',
        planId: 'ielts',
        subjectId: 'ielts-english',
        startedAt: utcMs(11, 10, 10, 0),
        endedAt: utcMs(11, 10, 11, 0),
        segments: [(utcMs(11, 10, 10, 0), utcMs(11, 10, 11, 0))],
      );
    }

    test('a plan filter returns only that plan, newest first', () async {
      await seed();

      final PageStream result = await firstPage(
        repo,
        limit: 50,
        criteria: const SessionCriteria(planId: 'bcs'),
      );

      expect(
        result.page.items.map((LogSessionItem i) => i.id).toList(),
        <String>['bcs-no-subject-tue', 'bcs-english-mon'],
      );
      expect(result.page.hasMore, isFalse);
    });

    test('a subject filter returns only that subject, across plans', () async {
      await seed();

      final PageStream result = await firstPage(
        repo,
        limit: 50,
        criteria: const SessionCriteria(subjectId: 'ielts-english'),
      );

      expect(
        result.page.items.map((LogSessionItem i) => i.id).toList(),
        <String>['ielts-english-tue', 'ielts-english-mon'],
      );
    });

    test('a subject wins when both a plan and a subject are given', () async {
      await seed();

      final PageStream result = await firstPage(
        repo,
        limit: 50,
        criteria: const SessionCriteria(
          planId: 'bcs',
          subjectId: 'ielts-english',
        ),
      );

      expect(
        result.page.items.map((LogSessionItem i) => i.id).toList(),
        <String>['ielts-english-tue', 'ielts-english-mon'],
      );
    });

    test('the instant window is [from, to)', () async {
      await insertSession(
        db,
        id: 'before',
        planId: 'bcs',
        startedAt: utcMs(11, 10, 0, 0) - 1,
        endedAt: utcMs(11, 10, 0, 0) + 1000,
        segments: [(utcMs(11, 10, 0, 0) - 1, utcMs(11, 10, 0, 0) + 1000)],
      );
      await insertSession(
        db,
        id: 'at-from',
        planId: 'bcs',
        startedAt: utcMs(11, 10, 0, 0),
        endedAt: utcMs(11, 10, 0, 30),
        segments: [(utcMs(11, 10, 0, 0), utcMs(11, 10, 0, 30))],
      );
      await insertSession(
        db,
        id: 'at-to',
        planId: 'bcs',
        startedAt: utcMs(11, 11, 0, 0),
        endedAt: utcMs(11, 11, 0, 30),
        segments: [(utcMs(11, 11, 0, 0), utcMs(11, 11, 0, 30))],
      );

      final PageStream result = await firstPage(
        repo,
        limit: 50,
        criteria: SessionCriteria(
          startedFromMs: utcMs(11, 10, 0, 0),
          startedToMsExclusive: utcMs(11, 11, 0, 0),
        ),
      );

      expect(
        result.page.items.map((LogSessionItem i) => i.id).toList(),
        <String>['at-from'],
      );
    });

    test('paging counts matching rows only', () async {
      await seed();

      // Two BCS rows exist; the IELTS rows must not count towards the page.
      final PageStream limit1 = await firstPage(
        repo,
        limit: 1,
        criteria: const SessionCriteria(planId: 'bcs'),
      );
      expect(limit1.page.items, hasLength(2));
      expect(limit1.page.hasMore, isTrue);
      await limit1.iterator.cancel();

      final PageStream limit2 = await firstPage(
        repo,
        limit: 2,
        criteria: const SessionCriteria(planId: 'bcs'),
      );
      expect(limit2.page.items, hasLength(2));
      expect(limit2.page.hasMore, isFalse);
    });

    test('unfiltered criteria keeps every row', () async {
      await seed();

      final PageStream result = await firstPage(repo, limit: 50);

      expect(result.page.items, hasLength(4));
      expect(result.page.hasMore, isFalse);
    });

    test('an unknown id returns an empty page', () async {
      await seed();

      final PageStream result = await firstPage(
        repo,
        limit: 50,
        criteria: const SessionCriteria(planId: 'missing'),
      );

      expect(result.page.items, isEmpty);
      expect(result.page.hasMore, isFalse);
    });
  });
  group('T-21 DriftLogRepository.getSession', () {
    late AppDatabase db;
    late DriftLogRepository repo;
    late String general;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      repo = DriftLogRepository(db);
      general = await generalPlanId(db);
    });

    test('reads one completed session with plan, subject and segments',
        () async {
      await insertSubject(
        db,
        id: 'sub-a',
        planId: general,
        name: 'English',
        color: 0xFFF2705E,
      );
      await insertSession(
        db,
        id: 's1',
        planId: general,
        subjectId: 'sub-a',
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [
          (utcMs(11, 10, 8, 0), utcMs(11, 10, 8, 30)),
          (utcMs(11, 10, 8, 45), utcMs(11, 10, 9, 0)),
        ],
      );

      final LogSessionItem? item = await repo
          .getSession('s1')
          .timeout(const Duration(seconds: 5));

      expect(item, isNotNull);
      expect(item!.id, 's1');
      expect(item.planName, 'General');
      expect(item.subjectName, 'English');
      expect(item.subjectColorArgb, 0xFFF2705E);
      expect(item.segments, hasLength(2));
      expect(item.segments.first.startAt, utcMs(11, 10, 8, 0));
      expect(item.isIncomplete, isFalse);
    });

    test('reads an active RUNNING session, unlike the edit snapshot', () async {
      await insertSession(
        db,
        id: 'running',
        planId: general,
        startedAt: utcMs(11, 10, 8, 0),
        status: dbconv.SessionStatus.running,
        segments: [(utcMs(11, 10, 8, 0), null)],
      );

      final LogSessionItem? item = await repo
          .getSession('running')
          .timeout(const Duration(seconds: 5));

      expect(item, isNotNull);
      expect(item!.isIncomplete, isTrue);
      expect(item.session.status.name, 'running');
      expect(item.segments.single.isOpen, isTrue);
    });

    test('returns null for an unknown id', () async {
      expect(
        await repo.getSession('missing').timeout(const Duration(seconds: 5)),
        isNull,
      );
    });

    test('an archived plan and subject still resolve', () async {
      await insertPlan(db, id: 'old-plan', name: 'Old plan', archived: true);
      await insertSubject(
        db,
        id: 'old-subject',
        planId: 'old-plan',
        name: 'Old subject',
        archived: true,
      );
      await insertSession(
        db,
        id: 'old-session',
        planId: 'old-plan',
        subjectId: 'old-subject',
        startedAt: utcMs(11, 10, 8, 0),
        endedAt: utcMs(11, 10, 9, 0),
        segments: [(utcMs(11, 10, 8, 0), utcMs(11, 10, 9, 0))],
      );

      final LogSessionItem? item = await repo
          .getSession('old-session')
          .timeout(const Duration(seconds: 5));
      expect(item?.planName, 'Old plan');
      expect(item?.subjectName, 'Old subject');
    });
  });
}
