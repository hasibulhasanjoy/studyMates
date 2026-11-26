import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/features/dashboard/data/drift_stats_repository.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/timer/domain/session.dart';

import '../../../support/session_seed.dart';

const int base = 1700000000000;
const int hour = 3600000;
const int minute = 60000;

StatsRangeWindow window({int startMs = base, int endMs = base + hour}) {
  const DateOnly day = DateOnly(2026, 11, 9);
  return StatsRangeWindow(
    kind: StatsRangeKind.day,
    selectedDate: day,
    firstDay: day,
    lastDay: day,
    startMs: startMs,
    endMs: endMs,
    days: const <DateOnly>[day],
  );
}

void main() {
  late AppDatabase db;
  late DriftStatsRepository repository;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.doWhenOpened((_) async {});
    repository = DriftStatsRepository(db);
    await seedPlan(db, id: 'p1');
    await seedSubject(db, id: 's1', planId: 'p1');
  });

  tearDown(() async {
    await db.close();
  });

  group('query filters', () {
    test('returns only COMPLETED sessions in [start, end)', () async {
      await seedSession(
        db,
        id: 'at-start',
        planId: 'p1',
        startedAt: base,
        endedAt: base + 5 * minute,
        segments: [(base, base + 5 * minute)],
      );
      await seedSession(
        db,
        id: 'inside',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 30 * minute,
        segments: [(base + 10 * minute, base + 30 * minute)],
      );
      await seedSession(
        db,
        id: 'before',
        planId: 'p1',
        startedAt: base - 1,
        endedAt: base + minute,
        segments: [(base - 1, base + minute)],
      );
      await seedSession(
        db,
        id: 'at-end',
        planId: 'p1',
        startedAt: base + hour,
        endedAt: base + hour + minute,
        segments: [(base + hour, base + hour + minute)],
      );
      await seedSession(
        db,
        id: 'running',
        planId: 'p1',
        startedAt: base + 20 * minute,
        status: dbconv.SessionStatus.running,
        segments: [(base + 20 * minute, null)],
      );
      await seedSession(
        db,
        id: 'paused',
        planId: 'p1',
        startedAt: base + 20 * minute,
        status: dbconv.SessionStatus.paused,
        segments: [(base + 20 * minute, base + 25 * minute)],
      );

      final List<StatsSession> sessions = await repository
          .watchCompletedSessions(window())
          .first;

      expect(
        sessions.map((StatsSession s) => s.id).toList(),
        <String>['at-start', 'inside'],
      );
    });

    test('maps plan, subject, note, source and flags', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        subjectId: 's1',
        startedAt: base + 10 * minute,
        endedAt: base + 40 * minute,
        source: dbconv.SessionSource.manual,
        note: 'Chapter 3',
        needsReview: true,
        segments: [(base + 10 * minute, base + 40 * minute)],
      );

      final StatsSession session =
          (await repository.watchCompletedSessions(window()).first).single;

      expect(session.id, 's');
      expect(session.planId, 'p1');
      expect(session.planName, 'BCS');
      expect(session.planColor, 0xFF5B5BD6);
      expect(session.subjectId, 's1');
      expect(session.subjectName, 'English');
      expect(session.subjectColor, isNull);
      expect(session.startedAtMs, base + 10 * minute);
      expect(session.endedAtMs, base + 40 * minute);
      expect(session.durationMs, 30 * minute);
      expect(session.note, 'Chapter 3');
      expect(session.source, SessionSource.manual);
      expect(session.needsReview, isTrue);
      expect(session.segments, hasLength(1));
    });

    test('a session with no subject has null subject fields', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [(base + 10 * minute, base + 20 * minute)],
      );

      final StatsSession session =
          (await repository.watchCompletedSessions(window()).first).single;
      expect(session.subjectId, isNull);
      expect(session.subjectName, isNull);
      expect(session.subjectColor, isNull);
    });

    test('archived plans and subjects are still read', () async {
      await (db.update(db.plans)..where((Plans p) => p.id.equals('p1')))
          .write(PlansCompanion(isArchived: Value<bool>(true)));
      await (db.update(db.subjects)..where((Subjects s) => s.id.equals('s1')))
          .write(SubjectsCompanion(isArchived: Value<bool>(true)));
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        subjectId: 's1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [(base + 10 * minute, base + 20 * minute)],
      );

      final StatsSession session =
          (await repository.watchCompletedSessions(window()).first).single;
      expect(session.planName, 'BCS');
      expect(session.subjectName, 'English');
    });

    test('segments come back ordered by start_at', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 40 * minute,
        segments: [
          (base + 30 * minute, base + 40 * minute),
          (base + 10 * minute, base + 20 * minute),
        ],
      );

      final StatsSession session =
          (await repository.watchCompletedSessions(window()).first).single;
      expect(
        session.segments.map((dynamic s) => s.startAt).toList(),
        <int>[base + 10 * minute, base + 30 * minute],
      );
      expect(session.durationMs, 20 * minute);
    });

    test('a session without segments is returned with an empty list', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [],
      );

      final StatsSession session =
          (await repository.watchCompletedSessions(window()).first).single;
      expect(session.segments, isEmpty);
      expect(session.durationMs, 0);
    });

    test('an open segment in a stored completed row stays open', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [(base + 10 * minute, null)],
      );

      final StatsSession session =
          (await repository.watchCompletedSessions(window()).first).single;
      expect(session.segments.single.endAt, isNull);
      expect(session.durationMs, 0);
    });

    test('an empty window throws ArgumentError', () {
      expect(
        () => repository.watchCompletedSessions(
          window(startMs: base, endMs: base),
        ),
        throwsArgumentError,
      );
    });
  });

  group('T-33 criteria', () {
    setUp(() async {
      await seedPlan(db, id: 'p2', name: 'IELTS');
      await seedSubject(db, id: 's2', planId: 'p2', name: 'English');
    });

    Future<void> seedAt(
      String id, {
      String planId = 'p1',
      String? subjectId,
      int startMs = base + 10 * minute,
      dbconv.SessionStatus status = dbconv.SessionStatus.completed,
    }) async {
      await seedSession(
        db,
        id: id,
        planId: planId,
        subjectId: subjectId,
        startedAt: startMs,
        endedAt: startMs + 10 * minute,
        status: status,
        segments: [(startMs, startMs + 10 * minute)],
      );
    }

    test('a plan filter returns only that plan and never an active session',
        () async {
      await seedAt('a', startMs: base + 10 * minute);
      await seedAt('b', planId: 'p2', startMs: base + 20 * minute);
      await seedAt(
        'running',
        startMs: base + 30 * minute,
        status: dbconv.SessionStatus.running,
      );

      final List<StatsSession> sessions = await repository
          .watchCompletedSessions(
            window(),
            criteria: const SessionCriteria(planId: 'p1'),
          )
          .first;

      expect(sessions.map((StatsSession s) => s.id).toList(), ['a']);
    });

    test('a subject wins when both a plan and a subject are given', () async {
      await seedAt('p1-s1', subjectId: 's1');
      await seedAt('p2-s2', planId: 'p2', subjectId: 's2');

      final List<StatsSession> sessions = await repository
          .watchCompletedSessions(
            window(),
            criteria: const SessionCriteria(planId: 'p1', subjectId: 's2'),
          )
          .first;

      expect(sessions.map((StatsSession s) => s.id).toList(), ['p2-s2']);
    });

    test('criteria AND with the window, inclusive start and exclusive end',
        () async {
      await seedAt('at-start', startMs: base);
      await seedAt('inside', startMs: base + 10 * minute);
      await seedAt('at-end', startMs: base + hour);

      final List<StatsSession> sessions = await repository
          .watchCompletedSessions(
            window(),
            criteria: const SessionCriteria(planId: 'p1'),
          )
          .first;

      expect(
        sessions.map((StatsSession s) => s.id).toList(),
        ['at-start', 'inside'],
      );
    });

    test('instant bounds narrow inside the window', () async {
      await seedAt('at-start', startMs: base);
      await seedAt('inside', startMs: base + 10 * minute);
      await seedAt('at-end', startMs: base + 20 * minute);

      final List<StatsSession> sessions = await repository
          .watchCompletedSessions(
            window(),
            criteria: SessionCriteria(
              startedFromMs: base + 10 * minute,
              startedToMsExclusive: base + 20 * minute,
            ),
          )
          .first;

      expect(sessions.map((StatsSession s) => s.id).toList(), ['inside']);
    });

    test('an unknown id returns no sessions', () async {
      await seedAt('a');

      final List<StatsSession> sessions = await repository
          .watchCompletedSessions(
            window(),
            criteria: const SessionCriteria(subjectId: 'missing'),
          )
          .first;

      expect(sessions, isEmpty);
    });

    test('unfiltered criteria keeps the existing window behaviour', () async {
      await seedAt('p1', startMs: base + 10 * minute);
      await seedAt('p2', planId: 'p2', startMs: base + 20 * minute);
      await seedAt(
        'running',
        startMs: base + 30 * minute,
        status: dbconv.SessionStatus.running,
      );

      final List<StatsSession> sessions = await repository
          .watchCompletedSessions(window())
          .first;

      expect(sessions.map((StatsSession s) => s.id).toList(), ['p1', 'p2']);
    });
  });
  group('reactivity', () {
    Future<List<List<StatsSession>>> listen() async {
      final List<List<StatsSession>> events = <List<StatsSession>>[];
      final subscription = repository
          .watchCompletedSessions(window())
          .listen(events.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue(times: 50);
      return events;
    }

    test('a new session inside the range re-emits', () async {
      final List<List<StatsSession>> events = await listen();
      expect(events, isNotEmpty);
      final int before = events.length;

      await seedSession(
        db,
        id: 'new',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [(base + 10 * minute, base + 20 * minute)],
      );
      await pumpEventQueue(times: 50);

      expect(events.length, greaterThan(before));
      expect(
        events.last.map((StatsSession s) => s.id).toList(),
        <String>['new'],
      );
    });

    test('a session update re-emits with the new values', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        note: 'old',
        segments: [(base + 10 * minute, base + 20 * minute)],
      );
      final List<List<StatsSession>> events = await listen();
      expect(events.last.single.note, 'old');

      await (db.update(db.sessions)..where((Sessions s) => s.id.equals('s')))
          .write(SessionsCompanion(note: Value<String?>('new')));
      await pumpEventQueue(times: 50);

      expect(events.last.single.note, 'new');
    });

    test('a new segment re-emits with the segment', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [(base + 10 * minute, base + 20 * minute)],
      );
      final List<List<StatsSession>> events = await listen();
      expect(events.last.single.durationMs, 10 * minute);

      await db
          .into(db.sessionSegments)
          .insert(
            SessionSegmentsCompanion.insert(
              id: 's-seg-2',
              sessionId: 's',
              startAt: base + 25 * minute,
              endAt: Value<int?>(base + 30 * minute),
              createdAt: base + 25 * minute,
              updatedAt: base + 25 * minute,
            ),
          );
      await pumpEventQueue(times: 50);

      expect(events.last.single.segments, hasLength(2));
      expect(events.last.single.durationMs, 15 * minute);
    });

    test('a deleted session re-emits without it', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [(base + 10 * minute, base + 20 * minute)],
      );
      final List<List<StatsSession>> events = await listen();
      expect(events.last, hasLength(1));

      await (db.delete(db.sessions)..where((Sessions s) => s.id.equals('s')))
          .go();
      await pumpEventQueue(times: 50);

      expect(events.last, isEmpty);
    });

    test('a plan rename re-emits with the new name', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [(base + 10 * minute, base + 20 * minute)],
      );
      final List<List<StatsSession>> events = await listen();
      expect(events.last.single.planName, 'BCS');

      await (db.update(db.plans)..where((Plans p) => p.id.equals('p1')))
          .write(PlansCompanion(name: Value<String>('Renamed')));
      await pumpEventQueue(times: 50);

      expect(events.last.single.planName, 'Renamed');
    });

    test('a subject colour change re-emits', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        subjectId: 's1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [(base + 10 * minute, base + 20 * minute)],
      );
      final List<List<StatsSession>> events = await listen();
      expect(events.last.single.subjectColor, isNull);

      await (db.update(db.subjects)..where((Subjects s) => s.id.equals('s1')))
          .write(SubjectsCompanion(color: Value<int?>(0xFFFF0000)));
      await pumpEventQueue(times: 50);

      expect(events.last.single.subjectColor, 0xFFFF0000);
    });

    test('a status change out of COMPLETED re-emits without the session',
        () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [(base + 10 * minute, base + 20 * minute)],
      );
      final List<List<StatsSession>> events = await listen();
      expect(events.last, hasLength(1));

      await (db.update(db.sessions)..where((Sessions s) => s.id.equals('s')))
          .write(
            SessionsCompanion(
              status: Value<dbconv.SessionStatus>(
                dbconv.SessionStatus.running,
              ),
            ),
          );
      await pumpEventQueue(times: 50);

      expect(events.last, isEmpty);
    });
  });

  group('bounded query plan', () {
    test('uses an index for sessions and never scans the whole table', () async {
      final int endMs = base + hour;
      final GenerationContext context = buildCompletedSessionsQuery(
        db,
        startMs: base,
        endMs: endMs,
      ).constructQuery();

      expect(context.boundVariables, hasLength(3));
      expect(context.boundVariables[0], dbconv.SessionStatus.completed.storedValue);
      expect(context.boundVariables[1], base);
      expect(context.boundVariables[2], endMs);
      expect(context.sql, contains('WHERE'));
      expect(context.sql, contains('started_at'));

      final List<QueryRow> rows = await db
          .customSelect(
            'EXPLAIN QUERY PLAN ${context.sql}',
            variables: <Variable<Object>>[
              for (final dynamic value in context.boundVariables)
                Variable<Object>(value as Object),
            ],
          )
          .get();
      final List<String> details = <String>[
        for (final QueryRow row in rows) row.read<String>('detail'),
      ];
      expect(details, isNotEmpty);

      expect(
        details.where(
          (String d) =>
              d.startsWith('SCAN sessions') && !d.contains('USING'),
        ),
        isEmpty,
        reason: 'sessions must be searched through an index: $details',
      );
      expect(
        details.any(
          (String d) => d.contains('sessions') && d.contains('INDEX'),
        ),
        isTrue,
        reason: 'expected an index on sessions: $details',
      );
      expect(
        details.where(
          (String d) =>
              d.startsWith('SCAN session_segments') && !d.contains('USING'),
        ),
        isEmpty,
        reason: 'segments must be looked up through an index: $details',
      );
    });
  });

  group('watchAllCompleted (T-32 lifetime totals)', () {
    test('returns every COMPLETED session across all dates, ascending',
        () async {
      for (int i = 0; i < 6; i++) {
        await seedSession(
          db,
          id: 'all-$i',
          planId: 'p1',
          startedAt: base - 400 * 24 * hour + i * 90 * 24 * hour,
          endedAt: base - 400 * 24 * hour + i * 90 * 24 * hour + 10 * minute,
          segments: [
            (base - 400 * 24 * hour + i * 90 * 24 * hour,
                base - 400 * 24 * hour + i * 90 * 24 * hour + 10 * minute),
          ],
        );
      }
      await seedSession(
        db,
        id: 'all-running',
        planId: 'p1',
        startedAt: base + 10 * minute,
        status: dbconv.SessionStatus.running,
        segments: [(base + 10 * minute, null)],
      );
      await seedSession(
        db,
        id: 'all-paused',
        planId: 'p1',
        startedAt: base + 20 * minute,
        status: dbconv.SessionStatus.paused,
        segments: [(base + 20 * minute, base + 25 * minute)],
      );

      final List<StatsSession> sessions = await repository
          .watchAllCompleted()
          .first;

      expect(
        sessions.map((StatsSession s) => s.id).toList(),
        <String>['all-0', 'all-1', 'all-2', 'all-3', 'all-4', 'all-5'],
      );
    });

    test('re-emits when a session stops being COMPLETED', () async {
      await seedSession(
        db,
        id: 's',
        planId: 'p1',
        startedAt: base + 10 * minute,
        endedAt: base + 20 * minute,
        segments: [(base + 10 * minute, base + 20 * minute)],
      );
      final List<List<StatsSession>> events = <List<StatsSession>>[];
      final subscription = repository.watchAllCompleted().listen(events.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue(times: 50);
      expect(events.last, hasLength(1));

      await (db.update(db.sessions)..where((Sessions s) => s.id.equals('s')))
          .write(
            SessionsCompanion(
              status: Value<dbconv.SessionStatus>(
                dbconv.SessionStatus.running,
              ),
            ),
          );
      await pumpEventQueue(times: 50);

      expect(events.last, isEmpty);
    });
  });

  group('watchRecentCompletedForSubject (T-32)', () {
    setUp(() async {
      await seedSubject(db, id: 's2', planId: 'p1', name: 'Math');
      await seedPlan(db, id: 'p2', name: 'IELTS');
    });

    test('returns the 10 newest sessions of one subject, newest first',
        () async {
      for (int i = 0; i < 12; i++) {
        await seedSession(
          db,
          id: 'recent-$i',
          planId: 'p1',
          subjectId: 's1',
          startedAt: base + i * hour,
          endedAt: base + i * hour + 10 * minute,
          segments: [(base + i * hour, base + i * hour + 10 * minute)],
        );
      }
      await seedSession(
        db,
        id: 'other-subject',
        planId: 'p1',
        subjectId: 's2',
        startedAt: base + 20 * hour,
        endedAt: base + 20 * hour + 10 * minute,
        segments: [(base + 20 * hour, base + 20 * hour + 10 * minute)],
      );

      final List<StatsSession> sessions = await repository
          .watchRecentCompletedForSubject('s1')
          .first;

      expect(sessions, hasLength(10));
      expect(
        sessions.map((StatsSession s) => s.id).toList(),
        <String>[
          for (int i = 11; i >= 2; i--) 'recent-$i',
        ],
      );
      expect(
        sessions.every((StatsSession s) => s.subjectId == 's1'),
        isTrue,
      );
    });

    test('keeps every segment of the limited sessions', () async {
      await seedSession(
        db,
        id: 'multi',
        planId: 'p1',
        subjectId: 's1',
        startedAt: base,
        endedAt: base + 90 * minute,
        segments: [
          (base, base + 30 * minute),
          (base + 60 * minute, base + 90 * minute),
        ],
      );

      final List<StatsSession> sessions = await repository
          .watchRecentCompletedForSubject('s1')
          .first;

      expect(sessions.single.segments, hasLength(2));
      expect(sessions.single.durationMs, 60 * minute);
    });

    test('excludes active sessions and honours limit 0', () async {
      await seedSession(
        db,
        id: 'done',
        planId: 'p1',
        subjectId: 's1',
        startedAt: base,
        endedAt: base + 10 * minute,
        segments: [(base, base + 10 * minute)],
      );
      await seedSession(
        db,
        id: 'active',
        planId: 'p1',
        subjectId: 's1',
        startedAt: base + 30 * minute,
        status: dbconv.SessionStatus.running,
        segments: [(base + 30 * minute, null)],
      );

      final List<StatsSession> completed = await repository
          .watchRecentCompletedForSubject('s1')
          .first;
      final List<StatsSession> none = await repository
          .watchRecentCompletedForSubject('s1', limit: 0)
          .first;

      expect(completed.map((StatsSession s) => s.id), <String>['done']);
      expect(none, isEmpty);
    });

    test('re-emits after a newer session is added', () async {
      await seedSession(
        db,
        id: 'first',
        planId: 'p1',
        subjectId: 's1',
        startedAt: base,
        endedAt: base + 10 * minute,
        segments: [(base, base + 10 * minute)],
      );
      final List<List<StatsSession>> events = <List<StatsSession>>[];
      final subscription = repository
          .watchRecentCompletedForSubject('s1')
          .listen(events.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue(times: 50);
      expect(events.last.map((StatsSession s) => s.id), <String>['first']);

      await seedSession(
        db,
        id: 'second',
        planId: 'p1',
        subjectId: 's1',
        startedAt: base + hour,
        endedAt: base + hour + 10 * minute,
        segments: [(base + hour, base + hour + 10 * minute)],
      );
      await pumpEventQueue(times: 50);

      expect(
        events.last.map((StatsSession s) => s.id),
        <String>['second', 'first'],
      );
    });
  });
}