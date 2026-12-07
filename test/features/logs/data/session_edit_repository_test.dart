@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:studymate/core/db/app_database.dart';
import 'package:studymate/core/db/converters.dart' as dbconv;
import 'package:studymate/core/db/tables.dart';
import 'package:studymate/core/domain/time/date_only.dart';
import 'package:studymate/core/domain/time/study_day.dart';
import 'package:studymate/core/domain/time/zone_rules.dart';
import 'package:studymate/features/logs/data/drift_log_repository.dart';
import 'package:studymate/features/logs/data/session_edit_providers.dart';
import 'package:studymate/features/logs/data/session_edit_repository_impl.dart';
import 'package:studymate/features/logs/domain/edit_models.dart';
import 'package:studymate/features/logs/domain/log_repository.dart';
import 'package:studymate/features/logs/domain/manual_session_draft.dart';
import 'package:studymate/features/logs/domain/pending_undo.dart';
import 'package:studymate/features/logs/domain/session_edit_repository.dart';
import 'package:studymate/features/timer/data/timer_providers.dart';
import 'package:studymate/features/timer/domain/segment.dart';
import 'package:studymate/features/timer/domain/session.dart' as domain;
import 'package:studymate/features/timer/domain/session_duration.dart';
import 'package:studymate/features/timer/domain/validation_error.dart';

import '../../../helpers/fake_clock.dart';
import '../../../support/test_timeouts.dart' as timeouts;
import '../../../support/tz_zone_rules.dart';

int utcMs(int hour, int minute) =>
    DateTime.utc(2026, 11, 11, hour, minute).millisecondsSinceEpoch;

/// Fixed test day, Wednesday 2026-11-11.
int ms(int hour, int minute) => utcMs(hour, minute);

Future<String> generalPlanId(AppDatabase db) async {
  final PlanRow row =
      await (db.select(db.plans)..where((Plans p) => p.isDefault.equals(true)))
          .getSingle();
  return row.id;
}

Future<void> seedPlan(AppDatabase db, {required String id, required String name}) {
  return db
      .into(db.plans)
      .insert(
        PlansCompanion.insert(
          id: id,
          name: name,
          color: 0xFF5B5BD6,
          icon: 'book',
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

Future<void> seedSubject(
  AppDatabase db, {
  required String id,
  required String planId,
  required String name,
}) {
  return db
      .into(db.subjects)
      .insert(
        SubjectsCompanion.insert(
          id: id,
          planId: planId,
          name: name,
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

/// Inserts one session and its segments in a single transaction.
Future<void> seedSession(
  AppDatabase db, {
  required String id,
  required String planId,
  String? subjectId,
  required int startedAt,
  int? endedAt,
  dbconv.SessionStatus status = dbconv.SessionStatus.completed,
  dbconv.SessionSource source = dbconv.SessionSource.timer,
  String? note,
  bool needsReview = false,
  required List<(int, int?)> segments,
  int? createdAt,
  int? updatedAt,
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
            note: Value<String?>(note),
            needsReview: Value<bool>(needsReview),
            createdAt: createdAt ?? startedAt,
            updatedAt: updatedAt ?? endedAt ?? startedAt,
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
              createdAt: createdAt ?? startedAt,
              updatedAt: createdAt ?? startedAt,
            ),
          );
    }
  });
}

/// A full, comparable copy of the sessions and segments tables.
final class DbSnapshot {
  const DbSnapshot({required this.sessions, required this.segments});

  final List<Map<String, Object?>> sessions;
  final List<Map<String, Object?>> segments;

  @override
  bool operator ==(Object other) {
    if (other is! DbSnapshot) return false;
    return _deepEq(sessions, other.sessions) &&
        _deepEq(segments, other.segments);
  }

  @override
  int get hashCode => Object.hash(sessions.length, segments.length);

  static bool _deepEq(
    List<Map<String, Object?>> a,
    List<Map<String, Object?>> b,
  ) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].length != b[i].length) return false;
      for (final String key in a[i].keys) {
        if (!b[i].containsKey(key)) return false;
        if (a[i][key] != b[i][key]) return false;
      }
    }
    return true;
  }

  @override
  String toString() =>
      'DbSnapshot(sessions: $sessions, segments: $segments)';
}

Future<DbSnapshot> snapshotOf(AppDatabase db) async {
  final List<SessionRow> sessions = await db.select(db.sessions).get();
  final List<SegmentRow> segments = await db.select(db.sessionSegments).get();

  final List<Map<String, Object?>> sessionMaps = sessions
      .map(
        (SessionRow s) => <String, Object?>{
          'id': s.id,
          'planId': s.planId,
          'subjectId': s.subjectId,
          'startedAt': s.startedAt,
          'endedAt': s.endedAt,
          'status': s.status.storedValue,
          'source': s.source.storedValue,
          'note': s.note,
          'needsReview': s.needsReview,
          'createdAt': s.createdAt,
          'updatedAt': s.updatedAt,
        },
      )
      .toList()
    ..sort((Map<String, Object?> a, Map<String, Object?> b) =>
        (a['id']! as String).compareTo(b['id']! as String));

  final List<Map<String, Object?>> segmentMaps = segments
      .map(
        (SegmentRow s) => <String, Object?>{
          'id': s.id,
          'sessionId': s.sessionId,
          'startAt': s.startAt,
          'endAt': s.endAt,
          'createdAt': s.createdAt,
          'updatedAt': s.updatedAt,
        },
      )
      .toList()
    ..sort((Map<String, Object?> a, Map<String, Object?> b) =>
        (a['id']! as String).compareTo(b['id']! as String));

  return DbSnapshot(sessions: sessionMaps, segments: segmentMaps);
}

Matcher editCode(ValidationCode code) {
  return isA<SessionEditException>().having(
    (SessionEditException e) => e.code,
    'code',
    code,
  );
}

List<Segment> domainSegments(SessionSnapshot snapshot) {
  return <Segment>[
    for (final SegmentSnapshot segment in snapshot.segments)
      Segment(
        id: segment.id,
        startAt: segment.startAt,
        endAt: segment.endAt,
      ),
  ];
}

Duration durationOf(SessionSnapshot snapshot, int nowMs) {
  return sessionDuration(domainSegments(snapshot), nowMs);
}

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late DriftSessionEditRepository repo;
  late String general;
  int generatedIds = 0;

  Future<void> expectUnchanged(
    Future<void> Function() action,
    Matcher error,
  ) async {
    final DbSnapshot before = await snapshotOf(db);
    await expectLater(action(), throwsA(error));
    expect(await snapshotOf(db), equals(before));
  }

  setUpAll(() {
    tzdata.initializeTimeZones();
  });

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    general = await generalPlanId(db);
    await seedPlan(db, id: 'plan-2', name: 'BCS');
    await seedSubject(db, id: 'sub-1', planId: general, name: 'English');
    await seedSubject(db, id: 'sub-2', planId: 'plan-2', name: 'Bangla');
    clock = FakeClock(ms(12, 0));
    generatedIds = 0;
    repo = DriftSessionEditRepository(db, clock.call, newId: () {
      generatedIds += 1;
      return 'gen-$generatedIds';
    });
    await seedSession(
      db,
      id: 's1',
      planId: general,
      subjectId: 'sub-1',
      startedAt: ms(8, 0),
      endedAt: ms(10, 0),
      note: 'original',
      needsReview: true,
      createdAt: ms(7, 0),
      updatedAt: ms(10, 0),
      segments: <(int, int?)>[
        (ms(8, 0), ms(8, 40)),
        (ms(9, 10), ms(10, 0)),
      ],
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('getSnapshot', () {
    test('returns null for a missing session', () async {
      expect(await repo.getSnapshot('missing'), isNull);
    });

    test('returns a completed session with chronological segments', () async {
      final SessionSnapshot? snapshot = await repo.getSnapshot('s1');
      expect(snapshot, isNotNull);
      expect(snapshot!.segments.map((SegmentSnapshot s) => s.id).toList(),
          <String>['s1-seg-0', 's1-seg-1']);
      expect(snapshot.note, 'original');
      expect(snapshot.needsReview, isTrue);
      expect(snapshot.createdAt, ms(7, 0));
      expect(snapshot.updatedAt, ms(10, 0));
    });

    test('returns null for an active session (no closed segments)', () async {
      await seedSession(
        db,
        id: 'r1',
        planId: general,
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(11, 0), null)],
      );
      expect(await repo.getSnapshot('r1'), isNull);
    });
  });

  group('findOverlappingSession', () {
    test('returns the earliest overlapping completed session', () async {
      await seedSession(
        db,
        id: 's2',
        planId: general,
        startedAt: ms(9, 0),
        endedAt: ms(10, 30),
        segments: <(int, int?)>[(ms(9, 0), ms(10, 30))],
      );
      await seedSession(
        db,
        id: 's3',
        planId: general,
        startedAt: ms(9, 20),
        endedAt: ms(9, 40),
        segments: <(int, int?)>[(ms(9, 20), ms(9, 40))],
      );

      final OccupiedRange? conflict = await repo.findOverlappingSession(
        sessionId: 's1',
        startMs: ms(9, 30),
        endMs: ms(10, 0),
        nowMs: clock.now,
      );

      expect(conflict, isNotNull);
      expect(conflict!.sessionId, 's2');
      expect(conflict.startedAt, ms(9, 0));
      expect(conflict.endedAt, ms(10, 30));
    });

    test('an active session occupies [startedAt, now]', () async {
      await seedSession(
        db,
        id: 'r1',
        planId: general,
        startedAt: ms(11, 30),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(11, 30), null)],
      );

      final OccupiedRange? conflict = await repo.findOverlappingSession(
        sessionId: 's1',
        startMs: ms(11, 45),
        endMs: ms(12, 30),
        nowMs: clock.now,
      );

      expect(conflict?.sessionId, 'r1');
      expect(conflict?.endedAt, isNull);
    });

    test('an active session that has not started yet is ignored', () async {
      await seedSession(
        db,
        id: 'future',
        planId: general,
        startedAt: ms(13, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(13, 0), null)],
      );
      expect(
        await repo.findOverlappingSession(
          sessionId: 's1',
          startMs: ms(11, 30),
          endMs: ms(12, 0),
          nowMs: clock.now,
        ),
        isNull,
      );
    });

    test('touching ranges do not overlap', () async {
      await seedSession(
        db,
        id: 's2',
        planId: general,
        startedAt: ms(10, 0),
        endedAt: ms(11, 0),
        segments: <(int, int?)>[(ms(10, 0), ms(11, 0))],
      );
      expect(
        await repo.findOverlappingSession(
          sessionId: 's1',
          startMs: ms(8, 30),
          endMs: ms(10, 0),
          nowMs: clock.now,
        ),
        isNull,
      );
    });

    test('the edited session itself is excluded', () async {
      expect(
        await repo.findOverlappingSession(
          sessionId: 's1',
          startMs: ms(8, 30),
          endMs: ms(9, 30),
          nowMs: clock.now,
        ),
        isNull,
      );
    });

    test('a range inside a pause only overlaps the session header', () async {
      // s1 spans 8:00-10:00 including its 8:40-9:10 pause (occupied range is
      // the whole session header, per T-20 decision D4).
      final OccupiedRange? conflict = await repo.findOverlappingSession(
        sessionId: 'other',
        startMs: ms(8, 45),
        endMs: ms(9, 0),
        nowMs: clock.now,
      );
      expect(conflict?.sessionId, 's1');
    });
  });

  group('saveEditedSession', () {
    test('dry run A: extending the last end gives 120 min', () async {
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      final EditOutcome outcome = await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(8, 0),
              endAt: ms(8, 40),
            ),
            EditedSegment(
              id: before.segments[1].id,
              startAt: ms(9, 10),
              endAt: ms(10, 30),
            ),
          ],
        ),
      );

      expect(outcome.previous, before);
      final SessionSnapshot after = outcome.current!;
      expect(after.startedAt, ms(8, 0));
      expect(after.endedAt, ms(10, 30));
      expect(durationOf(after, clock.now), const Duration(minutes: 120));
      expect(after.updatedAt, clock.now);
      expect(after.createdAt, before.createdAt);
      expect(after.status, domain.SessionStatus.completed);
      expect(after.source, before.source);
      expect(await repo.getSnapshot('s1'), after);
    });

    test('dry run B: dropping the second segment and trimming gives 20 min',
        () async {
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      final EditOutcome outcome = await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(8, 0),
              endAt: ms(8, 20),
            ),
          ],
        ),
      );

      final SessionSnapshot after = outcome.current!;
      expect(after.segments, hasLength(1));
      expect(after.startedAt, ms(8, 0));
      expect(after.endedAt, ms(8, 20));
      expect(durationOf(after, clock.now), const Duration(minutes: 20));
      expect(after.updatedAt, clock.now);
      expect(after.createdAt, before.createdAt);
    });

    test('plan, subject, note and needs_review are updated', () async {
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      expect(before.needsReview, isTrue);
      final EditOutcome outcome = await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: 'plan-2',
          subjectId: 'sub-2',
          note: '  BCS preparation  ',
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(8, 0),
              endAt: ms(8, 40),
            ),
          ],
        ),
      );

      final SessionSnapshot after = outcome.current!;
      expect(after.planId, 'plan-2');
      expect(after.subjectId, 'sub-2');
      expect(after.note, 'BCS preparation');
      expect(after.needsReview, isFalse);
      expect(after.updatedAt, clock.now);
      expect(after.status, domain.SessionStatus.completed);
      expect(after.source, before.source);
    });

    test('a blank note is stored as null', () async {
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      final EditOutcome outcome = await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: null,
          note: '   ',
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(8, 0),
              endAt: ms(8, 40),
            ),
          ],
        ),
      );
      expect(outcome.current!.note, isNull);
      expect(outcome.current!.subjectId, isNull);
      final SessionRow row = await (db.select(db.sessions)
            ..where((Sessions t) => t.id.equals('s1')))
          .getSingle();
      expect(row.note, isNull);
      expect(row.subjectId, isNull);
    });

    test('provided segment ids are kept and null ids are generated', () async {
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      final EditOutcome outcome = await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[1].id,
              startAt: ms(9, 10),
              endAt: ms(10, 0),
            ),
            EditedSegment(startAt: ms(10, 10), endAt: ms(10, 40)),
          ],
        ),
      );
      final SessionSnapshot after = outcome.current!;
      expect(after.segments[0].id, 's1-seg-1');
      expect(after.segments[1].id, 'gen-1');
    });

    test('extending over the session own old range is valid', () async {
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      final EditOutcome outcome = await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(7, 30),
              endAt: ms(11, 0),
            ),
          ],
        ),
      );
      expect(outcome.current!.startedAt, ms(7, 30));
      expect(outcome.current!.endedAt, ms(11, 0));
    });

    test('I2, I3, I4 and I7 hold after a save', () async {
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(startAt: ms(8, 0), endAt: ms(8, 40)),
            EditedSegment(startAt: ms(9, 0), endAt: ms(9, 30)),
          ],
        ),
      );

      final SessionRow row = await (db.select(db.sessions)
            ..where((Sessions t) => t.id.equals('s1')))
          .getSingle();
      final List<SegmentRow> segments = await (db.select(db.sessionSegments)
            ..where((SessionSegments t) => t.sessionId.equals('s1'))
            ..orderBy(<OrderingTerm Function(SessionSegments)>[
              (SessionSegments t) => OrderingTerm.asc(t.startAt),
            ]))
          .get();

      expect(segments, isNotEmpty);
      expect(segments.every((SegmentRow s) => s.endAt != null), isTrue);
      for (int i = 1; i < segments.length; i++) {
        expect(segments[i].startAt,
            greaterThanOrEqualTo(segments[i - 1].endAt!));
      }
      expect(row.startedAt, segments.first.startAt);
      expect(row.endedAt, segments.last.endAt);
      expect(row.endedAt, isNotNull);
      expect(row.status.storedValue, 'COMPLETED');

      final SubjectRow subject = await (db.select(db.subjects)
            ..where((Subjects t) => t.id.equals(row.subjectId!)))
          .getSingle();
      expect(subject.planId, row.planId);
    });

    test('moving the first start across 04:00 changes the study day', () async {
      final ZoneRules zone = TzZoneRules(tz.UTC);
      const int dayStartMinutes = 4 * 60;
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;

      final EditOutcome lateOutcome = await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(5, 0),
              endAt: ms(5, 40),
            ),
          ],
        ),
      );
      expect(
        StudyDay.studyDayOf(
          lateOutcome.current!.startedAt,
          dayStartMinutes,
          zone,
        ),
        const DateOnly(2026, 11, 11),
      );

      final EditOutcome earlyOutcome = await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(3, 0),
              endAt: ms(3, 40),
            ),
          ],
        ),
      );
      expect(
        StudyDay.studyDayOf(
          earlyOutcome.current!.startedAt,
          dayStartMinutes,
          zone,
        ),
        const DateOnly(2026, 11, 10),
      );
    });

    test('a Drift watch emits again after a save', () async {
      final Stream<List<SegmentRow>> stream =
          (db.select(db.sessionSegments)
                ..where((SessionSegments t) => t.sessionId.equals('s1'))
                ..orderBy(<OrderingTerm Function(SessionSegments)>[
                  (SessionSegments t) => OrderingTerm.asc(t.startAt),
                ]))
              .watch();
      final StreamIterator<List<SegmentRow>> iterator =
          StreamIterator<List<SegmentRow>>(stream);
      addTearDown(iterator.cancel);

      expect(
        await iterator.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(8, 0),
              endAt: ms(8, 40),
            ),
            EditedSegment(
              id: before.segments[1].id,
              startAt: ms(9, 10),
              endAt: ms(10, 30),
            ),
          ],
        ),
      );

      expect(
        await iterator.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(iterator.current.last.endAt, ms(10, 30));
    });

    test('a failing segment insert rolls the whole save back (atomicity)',
        () async {
      final DbSnapshot before = await snapshotOf(db);
      final SessionSnapshot stored = (await repo.getSnapshot('s1'))!;
      await expectLater(
        repo.saveEditedSession(
          SessionEditInput(
            sessionId: 's1',
            planId: general,
            subjectId: 'sub-1',
            note: stored.note,
            segments: <EditedSegment>[
              const EditedSegment(id: 'dup', startAt: 0, endAt: 0),
              EditedSegment(id: 'dup', startAt: ms(9, 0), endAt: ms(9, 30)),
            ],
          ),
        ),
        throwsA(anything),
      );
      expect(await snapshotOf(db), equals(before));
      expect(await repo.getSnapshot('s1'), stored);
    });

    test('the segment list is validated before anything is written', () async {
      await expectUnchanged(
        () => repo.saveEditedSession(
          SessionEditInput(
            sessionId: 's1',
            planId: general,
            subjectId: 'sub-1',
            note: null,
            segments: const <EditedSegment>[
              EditedSegment(startAt: 0, endAt: 0),
            ],
          ),
        ),
        editCode(ValidationCode.eEndBeforeStart),
      );
    });
  });

  group('save rejections leave the database unchanged', () {
    SessionEditInput inputFor(
      List<EditedSegment> segments, {
      String sessionId = 's1',
      String? planId,
      String? subjectId = 'sub-1',
      String? note = 'original',
    }) {
      return SessionEditInput(
        sessionId: sessionId,
        planId: planId ?? general,
        subjectId: subjectId,
        note: note,
        segments: segments,
      );
    }

    test('missing session -> E_NOT_FOUND', () async {
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              const EditedSegment(startAt: 0, endAt: 0),
            ],
            sessionId: 'missing',
          ),
        ),
        editCode(ValidationCode.eNotFound),
      );
    });

    test('RUNNING session -> E_SESSION_NOT_COMPLETED', () async {
      await seedSession(
        db,
        id: 'r1',
        planId: general,
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(11, 0), null)],
      );
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(11, 0), endAt: ms(11, 30)),
            ],
            sessionId: 'r1',
          ),
        ),
        editCode(ValidationCode.eSessionNotCompleted),
      );
    });

    test('PAUSED session -> E_SESSION_NOT_COMPLETED', () async {
      await seedSession(
        db,
        id: 'p1',
        planId: general,
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.paused,
        segments: <(int, int?)>[(ms(11, 0), ms(11, 10))],
      );
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(11, 0), endAt: ms(11, 30)),
            ],
            sessionId: 'p1',
          ),
        ),
        editCode(ValidationCode.eSessionNotCompleted),
      );
    });

    test('overlap with another completed session -> E_OVERLAP', () async {
      await seedSession(
        db,
        id: 's2',
        planId: general,
        startedAt: ms(7, 0),
        endedAt: ms(8, 30),
        segments: <(int, int?)>[(ms(7, 0), ms(8, 30))],
      );
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(8, 0), endAt: ms(9, 0)),
            ],
          ),
        ),
        editCode(ValidationCode.eOverlap),
      );
    });

    test('overlap with an active session -> E_OVERLAP', () async {
      await seedSession(
        db,
        id: 'a1',
        planId: general,
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(11, 0), null)],
      );
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(11, 0), endAt: ms(11, 30)),
            ],
          ),
        ),
        editCode(ValidationCode.eOverlap),
      );
    });

    test('future time -> E_FUTURE', () async {
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(8, 0), endAt: ms(12, 1)),
            ],
          ),
        ),
        editCode(ValidationCode.eFuture),
      );
    });

    test('empty segment list -> E_NO_TIME', () async {
      await expectUnchanged(
        () => repo.saveEditedSession(inputFor(const <EditedSegment>[])),
        editCode(ValidationCode.eNoTime),
      );
    });

    test('end before start -> E_END_BEFORE_START', () async {
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(9, 0), endAt: ms(8, 0)),
            ],
          ),
        ),
        editCode(ValidationCode.eEndBeforeStart),
      );
    });

    test('segments overlapping each other -> E_SEGMENT_ORDER', () async {
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(8, 0), endAt: ms(9, 30)),
              EditedSegment(startAt: ms(8, 30), endAt: ms(9, 0)),
            ],
          ),
        ),
        editCode(ValidationCode.eSegmentOrder),
      );
    });

    test('note longer than 280 runes -> E_NOTE_TOO_LONG', () async {
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(8, 0), endAt: ms(8, 40)),
            ],
            note: 'a' * 281,
          ),
        ),
        editCode(ValidationCode.eNoteTooLong),
      );
    });

    test('subject from another plan -> E_SUBJECT_PLAN_MISMATCH', () async {
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(8, 0), endAt: ms(8, 40)),
            ],
            subjectId: 'sub-2',
          ),
        ),
        editCode(ValidationCode.eSubjectPlanMismatch),
      );
    });

    test('missing plan -> E_NOT_FOUND', () async {
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(8, 0), endAt: ms(8, 40)),
            ],
            planId: 'missing-plan',
            subjectId: null,
          ),
        ),
        editCode(ValidationCode.eNotFound),
      );
    });

    test('missing subject -> E_NOT_FOUND', () async {
      await expectUnchanged(
        () => repo.saveEditedSession(
          inputFor(
            <EditedSegment>[
              EditedSegment(startAt: ms(8, 0), endAt: ms(8, 40)),
            ],
            subjectId: 'missing-subject',
          ),
        ),
        editCode(ValidationCode.eNotFound),
      );
    });
  });

  group('mergeAdjacentSegments', () {
    test('merging removes the pause and keeps the total range', () async {
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      final EditOutcome outcome = await repo.mergeAdjacentSegments(
        sessionId: 's1',
        firstSegmentIndex: 0,
      );
      expect(outcome.previous, before);

      final SessionSnapshot after = outcome.current!;
      expect(after.segments, hasLength(1));
      expect(after.segments.single.id, before.segments.first.id);
      expect(after.segments.single.startAt, ms(8, 0));
      expect(after.segments.single.endAt, ms(10, 0));
      expect(after.startedAt, ms(8, 0));
      expect(after.endedAt, ms(10, 0));
      expect(durationOf(after, clock.now), const Duration(minutes: 120));
      expect(after.updatedAt, clock.now);
      expect(await repo.getSnapshot('s1'), after);
    });

    test('a middle merge in a three-segment session works', () async {
      await seedSession(
        db,
        id: 's3',
        planId: general,
        startedAt: ms(4, 0),
        endedAt: ms(6, 30),
        segments: <(int, int?)>[
          (ms(4, 0), ms(4, 30)),
          (ms(5, 0), ms(5, 30)),
          (ms(6, 0), ms(6, 30)),
        ],
      );
      final EditOutcome outcome = await repo.mergeAdjacentSegments(
        sessionId: 's3',
        firstSegmentIndex: 1,
      );
      final SessionSnapshot after = outcome.current!;
      expect(after.segments, hasLength(2));
      expect(after.segments[1].startAt, ms(5, 0));
      expect(after.segments[1].endAt, ms(6, 30));
      expect(after.startedAt, ms(4, 0));
      expect(after.endedAt, ms(6, 30));
      expect(durationOf(after, clock.now), const Duration(minutes: 120));
    });

    test('an invalid index leaves the database unchanged', () async {
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      await expectUnchanged(
        () => repo.mergeAdjacentSegments(
          sessionId: 's1',
          firstSegmentIndex: 5,
        ),
        isA<ArgumentError>(),
      );
      expect(await repo.getSnapshot('s1'), before);
    });

    test('an active session is rejected', () async {
      await seedSession(
        db,
        id: 'r1',
        planId: general,
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(11, 0), null)],
      );
      await expectUnchanged(
        () => repo.mergeAdjacentSegments(
          sessionId: 'r1',
          firstSegmentIndex: 0,
        ),
        editCode(ValidationCode.eSessionNotCompleted),
      );
    });
  });

  group('deleteSession', () {
    test('deletes the session and its segments by cascade', () async {
      final SessionSnapshot before = (await repo.getSnapshot('s1'))!;
      final EditOutcome outcome = await repo.deleteSession('s1');
      expect(outcome.previous, before);
      expect(outcome.current, isNull);
      expect(await repo.getSnapshot('s1'), isNull);

      final List<SessionRow> sessions = await (db.select(db.sessions)
            ..where((Sessions t) => t.id.equals('s1')))
          .get();
      final List<SegmentRow> segments = await (db.select(db.sessionSegments)
            ..where((SessionSegments t) => t.sessionId.equals('s1')))
          .get();
      expect(sessions, isEmpty);
      expect(segments, isEmpty);
    });

    test('RUNNING session -> E_SESSION_NOT_COMPLETED', () async {
      await seedSession(
        db,
        id: 'r1',
        planId: general,
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(11, 0), null)],
      );
      await expectUnchanged(
        () => repo.deleteSession('r1'),
        editCode(ValidationCode.eSessionNotCompleted),
      );
    });

    test('PAUSED session -> E_SESSION_NOT_COMPLETED', () async {
      await seedSession(
        db,
        id: 'p1',
        planId: general,
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.paused,
        segments: <(int, int?)>[(ms(11, 0), ms(11, 10))],
      );
      await expectUnchanged(
        () => repo.deleteSession('p1'),
        editCode(ValidationCode.eSessionNotCompleted),
      );
    });

    test('missing session -> E_NOT_FOUND', () async {
      await expectUnchanged(
        () => repo.deleteSession('missing'),
        editCode(ValidationCode.eNotFound),
      );
    });
  });

  group('restoreSession (T-23)', () {
    /// The stored completed snapshot with an ACTIVE status and no end.
    SessionSnapshot pausedLike(SessionSnapshot snapshot) {
      return SessionSnapshot(
        id: snapshot.id,
        planId: snapshot.planId,
        subjectId: snapshot.subjectId,
        startedAt: snapshot.startedAt,
        endedAt: null,
        status: domain.SessionStatus.paused,
        source: snapshot.source,
        note: snapshot.note,
        needsReview: snapshot.needsReview,
        createdAt: snapshot.createdAt,
        updatedAt: snapshot.updatedAt,
        segments: snapshot.segments,
      );
    }

    /// The same session still RUNNING: one open segment after the last end.
    SessionSnapshot runningLike(SessionSnapshot snapshot) {
      return SessionSnapshot(
        id: snapshot.id,
        planId: snapshot.planId,
        subjectId: snapshot.subjectId,
        startedAt: snapshot.startedAt,
        endedAt: null,
        status: domain.SessionStatus.running,
        source: snapshot.source,
        note: snapshot.note,
        needsReview: snapshot.needsReview,
        createdAt: snapshot.createdAt,
        updatedAt: snapshot.updatedAt,
        segments: <SegmentSnapshot>[
          ...snapshot.segments,
          SegmentSnapshot(
            id: 'open',
            startAt: snapshot.endedAt!,
            endAt: null,
          ),
        ],
      );
    }

    /// The same range and segments under a different owner.
    SessionSnapshot withOwner(
      SessionSnapshot snapshot, {
      required String planId,
      required String? subjectId,
    }) {
      return SessionSnapshot(
        id: snapshot.id,
        planId: planId,
        subjectId: subjectId,
        startedAt: snapshot.startedAt,
        endedAt: snapshot.endedAt,
        status: snapshot.status,
        source: snapshot.source,
        note: snapshot.note,
        needsReview: snapshot.needsReview,
        createdAt: snapshot.createdAt,
        updatedAt: snapshot.updatedAt,
        segments: snapshot.segments,
      );
    }

    test('R1 getSessionSnapshot returns completed and active rows', () async {
      final SessionSnapshot? completed = await repo.getSessionSnapshot('s1');
      expect(completed, isNotNull);
      expect(completed!.status, domain.SessionStatus.completed);

      await seedSession(
        db,
        id: 'r1',
        planId: general,
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(11, 0), null)],
      );
      final SessionSnapshot? running = await repo.getSessionSnapshot('r1');
      expect(running, isNotNull);
      expect(running!.status, domain.SessionStatus.running);
      expect(running.endedAt, isNull);
      expect(running.segments.single.endAt, isNull);

      expect(await repo.getSessionSnapshot('missing'), isNull);
      // getSnapshot keeps its completed-only contract.
      expect(await repo.getSnapshot('r1'), isNull);
    });

    test('R2 restores a deleted session with every stored column', () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      await repo.deleteSession('s1');

      final EditOutcome outcome = await repo.restoreSession(before);
      expect(outcome.previous, isNull);
      expect(outcome.current, before);

      final SessionSnapshot after = (await repo.getSessionSnapshot('s1'))!;
      expect(after, before);
      expect(
        after.segments.map((SegmentSnapshot s) => s.id).toList(),
        <String>['s1-seg-0', 's1-seg-1'],
      );

      final SessionRow row = await (db.select(db.sessions)
            ..where((Sessions t) => t.id.equals('s1')))
          .getSingle();
      expect(row.planId, general);
      expect(row.subjectId, 'sub-1');
      expect(row.startedAt, ms(8, 0));
      expect(row.endedAt, ms(10, 0));
      expect(row.status.storedValue, 'COMPLETED');
      expect(row.source.storedValue, 'TIMER');
      expect(row.note, 'original');
      expect(row.needsReview, isTrue);
      expect(row.createdAt, ms(7, 0));
      expect(row.updatedAt, ms(10, 0));

      final List<SegmentRow> segments = await (db.select(db.sessionSegments)
            ..where((SessionSegments t) => t.sessionId.equals('s1'))
            ..orderBy(<OrderingTerm Function(SessionSegments)>[
              (SessionSegments t) => OrderingTerm.asc(t.startAt),
            ]))
          .get();
      expect(segments.map((SegmentRow s) => s.id).toList(),
          <String>['s1-seg-0', 's1-seg-1']);
      expect(segments[0].startAt, ms(8, 0));
      expect(segments[0].endAt, ms(8, 40));
      expect(segments[1].startAt, ms(9, 10));
      expect(segments[1].endAt, ms(10, 0));
    });

    test('R3 restores the state before an edit and keeps updated_at',
        () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      final EditOutcome edit = await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: 'edited',
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(8, 0),
              endAt: ms(11, 0),
            ),
          ],
        ),
      );
      final SessionSnapshot edited = edit.current!;
      expect(edited.updatedAt, clock.now);
      expect(durationOf(edited, clock.now), const Duration(minutes: 180));

      final EditOutcome outcome = await repo.restoreSession(before);
      expect(outcome.previous, edited);
      expect(outcome.current, before);

      final SessionSnapshot after = (await repo.getSessionSnapshot('s1'))!;
      expect(after, before);
      expect(after.updatedAt, before.updatedAt);
      expect(after.updatedAt, ms(10, 0));
      expect(after.note, 'original');
      expect(durationOf(after, clock.now), const Duration(minutes: 90));
    });

    test('R4 restores a dropped segment and its trimmed end', () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(8, 0),
              endAt: ms(8, 20),
            ),
          ],
        ),
      );

      await repo.restoreSession(before);
      final SessionSnapshot after = (await repo.getSessionSnapshot('s1'))!;
      expect(after, before);
      expect(after.segments, hasLength(2));
      expect(after.endedAt, ms(10, 0));
      expect(durationOf(after, clock.now), const Duration(minutes: 90));
    });

    test('R5 restores the study day after a move across 04:00', () async {
      final ZoneRules zone = TzZoneRules(tz.UTC);
      const int dayStartMinutes = 4 * 60;
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      final EditOutcome moved = await repo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(3, 0),
              endAt: ms(3, 40),
            ),
          ],
        ),
      );
      expect(
        StudyDay.studyDayOf(
          moved.current!.startedAt,
          dayStartMinutes,
          zone,
        ),
        const DateOnly(2026, 11, 10),
      );

      await repo.restoreSession(before);
      final SessionSnapshot after = (await repo.getSessionSnapshot('s1'))!;
      expect(
        StudyDay.studyDayOf(after.startedAt, dayStartMinutes, zone),
        const DateOnly(2026, 11, 11),
      );
      expect(after, before);
    });

    test('R6 restores a merged pause', () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      final EditOutcome merged = await repo.mergeAdjacentSegments(
        sessionId: 's1',
        firstSegmentIndex: 0,
      );
      expect(merged.current!.segments, hasLength(1));
      expect(
        durationOf(merged.current!, clock.now),
        const Duration(minutes: 120),
      );

      await repo.restoreSession(before);
      final SessionSnapshot after = (await repo.getSessionSnapshot('s1'))!;
      expect(after, before);
      expect(after.segments, hasLength(2));
      expect(
        durationOf(after, clock.now),
        const Duration(minutes: 90),
      );
    });

    test('R7 a new session in the range gives E_OVERLAP and no write',
        () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      await repo.deleteSession('s1');
      await seedSession(
        db,
        id: 's2',
        planId: general,
        startedAt: ms(9, 0),
        endedAt: ms(9, 30),
        segments: <(int, int?)>[(ms(9, 0), ms(9, 30))],
      );
      final Matcher overlap = isA<SessionEditException>()
          .having((SessionEditException e) => e.code, 'code',
              ValidationCode.eOverlap)
          .having(
            (SessionEditException e) => e.conflict,
            'conflict',
            OccupiedRange(
              sessionId: 's2',
              startedAt: ms(9, 0),
              endedAt: ms(9, 30),
            ),
          );

      await expectUnchanged(() => repo.restoreSession(before), overlap);
      expect(await repo.getSessionSnapshot('s1'), isNull);
      expect(await repo.getSessionSnapshot('s2'), isNotNull);
    });

    test('R8 an overlapping active session rejects, a later one does not',
        () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      await repo.deleteSession('s1');
      await seedSession(
        db,
        id: 'a1',
        planId: general,
        startedAt: ms(8, 30),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(8, 30), null)],
      );
      await expectUnchanged(
        () => repo.restoreSession(before),
        editCode(ValidationCode.eOverlap),
      );

      await (db.delete(db.sessions)
            ..where((Sessions t) => t.id.equals('a1')))
          .go();
      await seedSession(
        db,
        id: 'a2',
        planId: general,
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(11, 0), null)],
      );
      final SessionSnapshot activeBefore =
          (await repo.getSessionSnapshot('a2'))!;

      final EditOutcome outcome = await repo.restoreSession(before);
      expect(outcome.current, before);
      expect(await repo.getSessionSnapshot('s1'), before);
      expect(await repo.getSessionSnapshot('a2'), activeBefore);
    });

    test('R9 an active snapshot needs to be the only active session',
        () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      await repo.deleteSession('s1');
      await seedSession(
        db,
        id: 'a1',
        planId: general,
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(11, 0), null)],
      );

      await expectUnchanged(
        () => repo.restoreSession(pausedLike(before)),
        editCode(ValidationCode.eActiveExists),
      );
      await expectUnchanged(
        () => repo.restoreSession(runningLike(before)),
        editCode(ValidationCode.eActiveExists),
      );
    });

    test('R9b a stored ACTIVE row with the same id is not overwritten',
        () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      await repo.deleteSession('s1');
      await seedSession(
        db,
        id: 's1',
        planId: general,
        subjectId: 'sub-1',
        startedAt: ms(11, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(11, 0), null)],
      );

      await expectUnchanged(
        () => repo.restoreSession(before),
        editCode(ValidationCode.eSessionNotCompleted),
      );
    });

    test('R10 a missing or mismatched owner gives UndoFailedException',
        () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      await repo.deleteSession('s1');

      await expectUnchanged(
        () => repo.restoreSession(
          withOwner(before, planId: 'missing-plan', subjectId: null),
        ),
        isA<UndoFailedException>(),
      );
      await expectUnchanged(
        () => repo.restoreSession(
          withOwner(before, planId: general, subjectId: 'missing-subject'),
        ),
        isA<UndoFailedException>(),
      );
      // sub-2 exists but belongs to plan-2, so I7 fails.
      await expectUnchanged(
        () => repo.restoreSession(
          withOwner(before, planId: general, subjectId: 'sub-2'),
        ),
        isA<UndoFailedException>(),
      );
    });

    test('R10b a deleted subject gives UndoFailedException', () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      await repo.deleteSession('s1');
      await (db.delete(db.subjects)
            ..where((Subjects t) => t.id.equals('sub-1')))
          .go();

      await expectUnchanged(
        () => repo.restoreSession(before),
        isA<UndoFailedException>(),
      );
    });

    test('R11 restoring twice keeps exactly one copy of every segment',
        () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      await repo.deleteSession('s1');
      await repo.restoreSession(before);
      final EditOutcome second = await repo.restoreSession(before);
      expect(second.previous, before);
      expect(second.current, before);

      expect(await repo.getSessionSnapshot('s1'), before);
      final List<SessionRow> sessions = await (db.select(db.sessions)
            ..where((Sessions t) => t.id.equals('s1')))
          .get();
      expect(sessions, hasLength(1));
      final List<SegmentRow> segments = await (db.select(db.sessionSegments)
            ..where((SessionSegments t) => t.sessionId.equals('s1')))
          .get();
      expect(segments, hasLength(2));
      expect(segments.map((SegmentRow s) => s.id).toSet(),
          <String>{'s1-seg-0', 's1-seg-1'});
    });

    test('R12 other sessions and their segments stay byte-identical',
        () async {
      await seedSession(
        db,
        id: 's2',
        planId: general,
        startedAt: ms(11, 0),
        endedAt: ms(11, 30),
        segments: <(int, int?)>[(ms(11, 0), ms(11, 30))],
      );
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      final SessionSnapshot otherBefore =
          (await repo.getSessionSnapshot('s2'))!;
      await repo.deleteSession('s1');
      final DbSnapshot dbBefore = await snapshotOf(db);

      await repo.restoreSession(before);
      final DbSnapshot dbAfter = await snapshotOf(db);
      expect(
        dbAfter.sessions.where((Map<String, Object?> m) => m['id'] == 's2'),
        dbBefore.sessions.where((Map<String, Object?> m) => m['id'] == 's2'),
      );
      expect(
        dbAfter.segments.where(
          (Map<String, Object?> m) => m['sessionId'] == 's2',
        ),
        dbBefore.segments.where(
          (Map<String, Object?> m) => m['sessionId'] == 's2',
        ),
      );
      expect(await repo.getSessionSnapshot('s2'), otherBefore);
    });

    test('R13 a malformed snapshot throws ArgumentError and writes nothing',
        () async {
      final SessionSnapshot before = (await repo.getSessionSnapshot('s1'))!;
      await repo.deleteSession('s1');
      final SessionSnapshot empty = SessionSnapshot(
        id: before.id,
        planId: before.planId,
        subjectId: before.subjectId,
        startedAt: before.startedAt,
        endedAt: before.endedAt,
        status: before.status,
        source: before.source,
        note: before.note,
        needsReview: before.needsReview,
        createdAt: before.createdAt,
        updatedAt: before.updatedAt,
        segments: const <SegmentSnapshot>[],
      );
      await expectUnchanged(
        () => repo.restoreSession(empty),
        isA<ArgumentError>(),
      );
      final SessionSnapshot wrongStart = SessionSnapshot(
        id: before.id,
        planId: before.planId,
        subjectId: before.subjectId,
        startedAt: ms(7, 0),
        endedAt: before.endedAt,
        status: before.status,
        source: before.source,
        note: before.note,
        needsReview: before.needsReview,
        createdAt: before.createdAt,
        updatedAt: before.updatedAt,
        segments: before.segments,
      );
      await expectUnchanged(
        () => repo.restoreSession(wrongStart),
        isA<ArgumentError>(),
      );
      expect(await repo.getSessionSnapshot('s1'), isNull);
    });
  });

  group('createManualSession (T-22)', () {
    setUp(() {
      clock.now = ms(23, 0);
    });

    Future<void> archivePlan(String id) async {
      await (db.update(db.plans)..where((Plans p) => p.id.equals(id))).write(
        const PlansCompanion(isArchived: Value<bool>(true)),
      );
    }

    Future<void> archiveSubject(String id) async {
      await (db.update(db.subjects)..where((Subjects s) => s.id.equals(id)))
          .write(const SubjectsCompanion(isArchived: Value<bool>(true)));
    }

    ManualSessionDraft manualDraft({
      String? planId,
      String? subjectId,
      required int start,
      required int end,
      String? note,
    }) {
      return ManualSessionDraft(
        planId: planId ?? general,
        subjectId: subjectId,
        startMs: start,
        endMs: end,
        note: note,
      );
    }

    test('saves one COMPLETED MANUAL session with one segment', () async {
      clock.now = ms(22, 0);

      final domain.Session created = await repo.createManualSession(
        manualDraft(
          subjectId: 'sub-1',
          start: ms(20, 0),
          end: ms(21, 30),
          note: '  read  ',
        ),
      );

      expect(created.id, 'gen-1');
      expect(created.planId, general);
      expect(created.subjectId, 'sub-1');
      expect(created.startedAt, ms(20, 0));
      expect(created.endedAt, ms(21, 30));
      expect(created.status, domain.SessionStatus.completed);
      expect(created.source, domain.SessionSource.manual);
      expect(created.note, 'read');
      expect(created.needsReview, isFalse);
      expect(created.createdAt, ms(22, 0));
      expect(created.updatedAt, ms(22, 0));
      expect(created.segments, hasLength(1));
      expect(created.segments.single.id, 'gen-2');
      expect(created.segments.single.startAt, ms(20, 0));
      expect(created.segments.single.endAt, ms(21, 30));

      final List<SessionRow> rows =
          await (db.select(db.sessions)
                ..where((Sessions t) => t.id.equals(created.id)))
              .get();
      expect(rows, hasLength(1));
      final List<SegmentRow> segments =
          await (db.select(db.sessionSegments)
                ..where((SessionSegments t) => t.sessionId.equals(created.id)))
              .get();
      expect(segments, hasLength(1));
    });

    test('saves a session without a subject (FR-SUB-5)', () async {
      final domain.Session created = await repo.createManualSession(
        manualDraft(start: ms(20, 0), end: ms(21, 0)),
      );

      expect(created.subjectId, isNull);
      expect(created.segments, hasLength(1));
    });

    test('rejects an archived plan with E_PLAN_ARCHIVED (FR-PLN-4)', () async {
      await archivePlan('plan-2');
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(
            planId: 'plan-2',
            subjectId: 'sub-2',
            start: ms(20, 0),
            end: ms(21, 0),
          ),
        ),
        editCode(ValidationCode.ePlanArchived),
      );
    });

    test('rejects an archived subject with E_SUBJECT_ARCHIVED (FR-SUB-4)',
        () async {
      await archiveSubject('sub-1');
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(subjectId: 'sub-1', start: ms(20, 0), end: ms(21, 0)),
        ),
        editCode(ValidationCode.eSubjectArchived),
      );
    });

    test('archived rows stay readable in existing history', () async {
      await archivePlan(general);
      await archiveSubject('sub-1');

      final SessionSnapshot? snapshot = await repo.getSnapshot('s1');
      expect(snapshot, isNotNull);
      expect(snapshot!.planId, general);
      expect(snapshot.subjectId, 'sub-1');
      expect(snapshot.segments, hasLength(2));
    });

    test('target errors take precedence over time errors (timer parity)',
        () async {
      // s1 occupies 08:00-10:00, so 09:00-09:30 also overlaps it.
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(planId: 'gone', start: ms(9, 0), end: ms(9, 30)),
        ),
        editCode(ValidationCode.eNotFound),
      );
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(
            planId: 'plan-2',
            subjectId: 'sub-1',
            start: ms(9, 0),
            end: ms(9, 30),
          ),
        ),
        editCode(ValidationCode.eSubjectPlanMismatch),
      );
      await archivePlan('plan-2');
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(
            planId: 'plan-2',
            subjectId: 'sub-2',
            start: ms(9, 0),
            end: ms(9, 30),
          ),
        ),
        editCode(ValidationCode.ePlanArchived),
      );
    });

    test('rejects an overlap with a completed session and writes nothing',
        () async {
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(start: ms(9, 0), end: ms(9, 30)),
        ),
        editCode(ValidationCode.eOverlap),
      );
    });

    test('rejects an overlap with a RUNNING session and writes nothing',
        () async {
      await seedSession(
        db,
        id: 'active',
        planId: general,
        startedAt: ms(19, 0),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(ms(19, 0), null)],
      );

      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(start: ms(18, 0), end: ms(20, 0)),
        ),
        editCode(ValidationCode.eOverlap),
      );
    });

    test('rejects an overlap with a PAUSED session and writes nothing',
        () async {
      await seedSession(
        db,
        id: 'active',
        planId: general,
        startedAt: ms(19, 0),
        status: dbconv.SessionStatus.paused,
        segments: <(int, int?)>[(ms(19, 0), null)],
      );

      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(start: ms(18, 0), end: ms(20, 0)),
        ),
        editCode(ValidationCode.eOverlap),
      );
    });

    test('rejects an end after now (E_FUTURE) and writes nothing', () async {
      clock.now = ms(22, 0);

      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(start: ms(21, 30), end: ms(22, 30)),
        ),
        editCode(ValidationCode.eFuture),
      );
    });

    test('rejects end before start and writes nothing', () async {
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(start: ms(21, 0), end: ms(20, 30)),
        ),
        editCode(ValidationCode.eEndBeforeStart),
      );
    });

    test('rejects a missing plan with E_NOT_FOUND and writes nothing',
        () async {
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(
            planId: 'missing-plan',
            start: ms(20, 0),
            end: ms(21, 0),
          ),
        ),
        editCode(ValidationCode.eNotFound),
      );
    });

    test('rejects a missing subject with E_NOT_FOUND and writes nothing',
        () async {
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(
            subjectId: 'missing-subject',
            start: ms(20, 0),
            end: ms(21, 0),
          ),
        ),
        editCode(ValidationCode.eNotFound),
      );
    });

    test('rejects a subject from another plan (I7) and writes nothing',
        () async {
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(
            subjectId: 'sub-2',
            start: ms(20, 0),
            end: ms(21, 0),
          ),
        ),
        editCode(ValidationCode.eSubjectPlanMismatch),
      );
    });

    test('rejects a note over 280 runes and writes nothing', () async {
      await expectUnchanged(
        () => repo.createManualSession(
          manualDraft(
            start: ms(20, 0),
            end: ms(21, 0),
            note: 'a' * 281,
          ),
        ),
        editCode(ValidationCode.eNoteTooLong),
      );
    });

    test('normalizes start, end and note before storing (A10)', () async {
      clock.now = ms(22, 0) + 1234;

      final domain.Session created = await repo.createManualSession(
        ManualSessionDraft(
          planId: general,
          subjectId: 'sub-1',
          startMs: ms(20, 0) + 42 * 1000 + 999,
          endMs: ms(21, 30) + 59 * 1000 + 321,
          note: '  hi  ',
        ),
      );

      expect(created.startedAt, ms(20, 0));
      expect(created.endedAt, ms(21, 30));
      expect(created.note, 'hi');
      expect(created.segments.single.startAt, ms(20, 0));
      expect(created.segments.single.endAt, ms(21, 30));
      // created_at/updated_at keep the injected clock value, not a floor.
      expect(created.createdAt, clock.now);
      expect(created.updatedAt, clock.now);
    });

    test('never writes settings (last_plan_id/last_subject_id)', () async {
      final List<SettingRow> before = await db.select(db.settings).get();

      await repo.createManualSession(
        manualDraft(
          subjectId: 'sub-1',
          start: ms(20, 0),
          end: ms(21, 0),
        ),
      );

      final List<SettingRow> after = await db.select(db.settings).get();
      expect(after.length, before.length);
      final Map<String, String?> beforeByKey = <String, String?>{
        for (final SettingRow row in before) row.key: row.value,
      };
      for (final SettingRow row in after) {
        expect(row.value, beforeByKey[row.key]);
      }
    });

    test('a second call creates a different session and keeps the first',
        () async {
      final domain.Session first = await repo.createManualSession(
        manualDraft(start: ms(20, 0), end: ms(21, 0)),
      );
      final domain.Session second = await repo.createManualSession(
        manualDraft(start: ms(21, 0), end: ms(22, 0)),
      );

      expect(second.id, isNot(first.id));
      expect(second.startedAt, ms(21, 0));

      final List<SessionRow> rows =
          await (db.select(db.sessions)
                ..where((Sessions t) => t.id.isIn(<String>[first.id, second.id])))
              .get();
      expect(rows, hasLength(2));
      final List<SegmentRow> segments =
          await (db.select(db.sessionSegments)
                ..where(
                  (SessionSegments t) => t.sessionId.isIn(<String>[
                    first.id,
                    second.id,
                  ]),
                ))
              .get();
      expect(segments, hasLength(2));
    });

    test('the log stream sees the new session', () async {
      final StreamIterator<LogPage> pages = StreamIterator<LogPage>(
        DriftLogRepository(db).watchLogPage(limit: 50),
      );
      addTearDown(pages.cancel);
      expect(await timeouts.within(pages.moveNext()), isTrue);

      final domain.Session created = await repo.createManualSession(
        manualDraft(
          subjectId: 'sub-1',
          start: ms(20, 0),
          end: ms(21, 30),
        ),
      );

      final LogPage page = await timeouts.nextWhere(
        pages,
        (LogPage value) => value.items.any((item) => item.id == created.id),
      );
      final item = page.items.firstWhere((item) => item.id == created.id);
      expect(item.isManual, isTrue);
      expect(item.session.source, domain.SessionSource.manual);
      expect(item.activeDuration, const Duration(minutes: 90));
      expect(item.countsTowardDayTotal, isTrue);
    });
  });

  group('sessionEditRepositoryProvider', () {
    test('resolves with the app database and clock and can save', () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock.call),
        ],
      );
      addTearDown(container.dispose);

      final SessionEditRepository providerRepo =
          container.read(sessionEditRepositoryProvider);
      final SessionSnapshot before = (await providerRepo.getSnapshot('s1'))!;
      await providerRepo.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: general,
          subjectId: 'sub-1',
          note: before.note,
          segments: <EditedSegment>[
            EditedSegment(
              id: before.segments[0].id,
              startAt: ms(8, 0),
              endAt: ms(8, 30),
            ),
          ],
        ),
      );
      final SessionSnapshot after = (await providerRepo.getSnapshot('s1'))!;
      expect(after.endedAt, ms(8, 30));
      expect(after.updatedAt, clock.now);
    });
  });
}
