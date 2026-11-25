@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/recovery/data/drift_recovery_repository.dart';
import 'package:studymates/features/recovery/domain/recovery_repository.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/db/db_test_utils.dart';
import '../../../helpers/fake_clock.dart';
import '../../../support/test_timeouts.dart' as timeouts;
import '../../../support/tz_zone_rules.dart';

/// Tuesday 10 November 2026, UTC.
int at(int day, int hour, [int minute = 0, int second = 0, int milli = 0]) {
  return DateTime.utc(
    2026,
    11,
    day,
    hour,
    minute,
    second,
    milli,
  ).millisecondsSinceEpoch;
}

/// Wednesday 11 November 2026, 07:00 UTC: the morning after the dry runs.
final int now = at(11, 7);

Future<String> defaultPlanId(AppDatabase db) async {
  final PlanRow row =
      await (db.select(db.plans)..where((Plans p) => p.isDefault.equals(true)))
          .getSingle();
  return row.id;
}

Future<void> seedPlan(
  AppDatabase db, {
  required String id,
  String name = 'BCS',
  int color = 0xFF5B5BD6,
}) {
  return db
      .into(db.plans)
      .insert(
        PlansCompanion.insert(
          id: id,
          name: name,
          color: color,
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
  String name = 'English',
  int? color,
}) {
  return db
      .into(db.subjects)
      .insert(
        SubjectsCompanion.insert(
          id: id,
          planId: planId,
          name: name,
          color: Value<int?>(color),
          createdAt: 0,
          updatedAt: 0,
        ),
      );
}

Future<void> seedSession(
  AppDatabase db, {
  required String id,
  required String planId,
  String? subjectId,
  required int startedAt,
  int? endedAt,
  dbconv.SessionStatus status = dbconv.SessionStatus.completed,
  String? note,
  bool needsReview = false,
  required List<(int, int?)> segments,
  int? segmentUpdatedAt,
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
            source: dbconv.SessionSource.timer,
            note: Value<String?>(note),
            needsReview: Value<bool>(needsReview),
            createdAt: startedAt,
            updatedAt: updatedAt ?? startedAt,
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
              createdAt: start,
              updatedAt: segmentUpdatedAt ?? start,
            ),
          );
    }
  });
}

/// A stable, comparable dump of the sessions and segments tables.
Future<Map<String, List<String>>> dbSnapshot(AppDatabase db) async {
  final List<SessionRow> sessions = await db.select(db.sessions).get();
  final List<SegmentRow> segments = await db.select(db.sessionSegments).get();
  return <String, List<String>>{
    'sessions': <String>[
      for (final SessionRow r in sessions)
        '${r.id}|${r.planId}|${r.subjectId}|${r.startedAt}|${r.endedAt}|'
            '${r.status.storedValue}|${r.source.storedValue}|${r.note}|'
            '${r.needsReview}|${r.createdAt}|${r.updatedAt}',
    ]..sort(),
    'segments': <String>[
      for (final SegmentRow r in segments)
        '${r.id}|${r.sessionId}|${r.startAt}|${r.endAt}|'
            '${r.createdAt}|${r.updatedAt}',
    ]..sort(),
  };
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  late AppDatabase db;
  late FakeClock clock;
  late SettingsRepository settings;
  late DriftRecoveryRepository repo;
  late String planId;

  setUp(() async {
    db = openMemoryDb();
    planId = await defaultPlanId(db);
    clock = FakeClock(now);
    settings = SettingsRepositoryImpl(db);
    repo = DriftRecoveryRepository(
      db,
      settings,
      clock.call,
      zone: TzZoneRules(tz.UTC),
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('watch', () {
    test('emits null immediately for a missing session', () async {
      final StreamIterator<RecoverySessionDetails?> iterator =
          StreamIterator<RecoverySessionDetails?>(repo.watch('missing'));
      addTearDown(iterator.cancel);

      expect(await timeouts.within(iterator.moveNext()), isTrue);
      expect(iterator.current, isNull);
    });

    test('emits the session, display data and other ranges', () async {
      await seedSubject(db, id: 's1', planId: planId, color: 0xFF2BB5A0);
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        subjectId: 's1',
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), null)],
      );
      await seedSession(
        db,
        id: 'other',
        planId: planId,
        startedAt: at(10, 18),
        endedAt: at(10, 19),
        segments: <(int, int?)>[(at(10, 18), at(10, 19))],
      );

      final StreamIterator<RecoverySessionDetails?> iterator =
          StreamIterator<RecoverySessionDetails?>(repo.watch('s1'));
      addTearDown(iterator.cancel);
      expect(await timeouts.within(iterator.moveNext()), isTrue);
      final RecoverySessionDetails details = iterator.current!;

      expect(details.session.id, 's1');
      expect(details.session.status, SessionStatus.running);
      expect(details.planName, 'General');
      expect(details.subjectName, 'English');
      expect(details.subjectColorArgb, 0xFF2BB5A0);
      expect(details.others, <OccupiedRange>[
        OccupiedRange(
          sessionId: 'other',
          startedAt: at(10, 18),
          endedAt: at(10, 19),
        ),
      ]);
    });

    test('emits null for an already completed session', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        endedAt: at(10, 21),
        segments: <(int, int?)>[(at(10, 20), at(10, 21))],
      );

      final StreamIterator<RecoverySessionDetails?> iterator =
          StreamIterator<RecoverySessionDetails?>(repo.watch('s1'));
      addTearDown(iterator.cancel);
      expect(await timeouts.within(iterator.moveNext()), isTrue);
      expect(iterator.current, isNull);
    });

    test('re-emits when only a segment row changes', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), at(10, 20, 40)), (at(10, 21), null)],
      );

      final StreamIterator<RecoverySessionDetails?> iterator =
          StreamIterator<RecoverySessionDetails?>(repo.watch('s1'));
      addTearDown(iterator.cancel);
      expect(await timeouts.within(iterator.moveNext()), isTrue);
      expect(iterator.current!.session.segments.first.endAt, at(10, 20, 40));

      await (db.update(db.sessionSegments)
            ..where((row) => row.id.equals('s1-seg-0')))
          .write(SessionSegmentsCompanion(endAt: Value<int?>(at(10, 20, 42))));

      final RecoverySessionDetails? next = await timeouts.nextWhere(
        iterator,
        (RecoverySessionDetails? value) =>
            value?.session.segments.first.endAt == at(10, 20, 42),
      );
      expect(next!.session.segments.first.endAt, at(10, 20, 42));
    });

    test('emits null after recover completes the session', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), null)],
      );
      final StreamIterator<RecoverySessionDetails?> iterator =
          StreamIterator<RecoverySessionDetails?>(repo.watch('s1'));
      addTearDown(iterator.cancel);
      expect(await timeouts.within(iterator.moveNext()), isTrue);
      expect(iterator.current, isNotNull);

      await repo.recover('s1', at(10, 22, 30));

      expect(await timeouts.nextWhere(iterator, (RecoverySessionDetails? d) => d == null), isNull);
    });
  });

  group('recover dry runs (§8.5)', () {
    test('RUNNING closes at 10:30 PM with 2h 30m on the start study day',
        () async {
      await settings.setLastUsed(planId: planId, subjectId: 's1');
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        subjectId: null,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        note: 'keep me',
        needsReview: true,
        segments: <(int, int?)>[(at(10, 20), null)],
      );

      final RecoveryOutcome outcome = await repo.recover('s1', at(10, 22, 30));

      expect(outcome.durationMs, const Duration(hours: 2, minutes: 30).inMilliseconds);
      expect(outcome.endedAt, at(10, 22, 30));
      expect(outcome.studyDay, const DateOnly(2026, 11, 10));

      final SessionRow row = await (db.select(db.sessions)
            ..where((s) => s.id.equals('s1')))
          .getSingle();
      expect(row.status, dbconv.SessionStatus.completed);
      expect(row.endedAt, at(10, 22, 30));
      expect(row.startedAt, at(10, 20));
      expect(row.updatedAt, now);
      expect(row.planId, planId);
      expect(row.source, dbconv.SessionSource.timer);
      expect(row.note, 'keep me');
      expect(row.needsReview, isTrue);

      final SegmentRow segment = await (db.select(db.sessionSegments)
            ..where((s) => s.id.equals('s1-seg-0')))
          .getSingle();
      expect(segment.startAt, at(10, 20));
      expect(segment.endAt, at(10, 22, 30));
      expect(segment.updatedAt, now);

      final lastUsed = await settings.read();
      expect(lastUsed.lastPlanId, planId);
      expect(lastUsed.lastSubjectId, 's1');
    });

    test('PAUSED at its exact pause time keeps rows untouched', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.paused,
        segmentUpdatedAt: 12345,
        updatedAt: 54321,
        segments: <(int, int?)>[
          (at(10, 20), at(10, 20, 40)),
          (at(10, 21), at(10, 21, 30)),
        ],
      );

      final RecoveryOutcome outcome = await repo.recover('s1', at(10, 21, 30));

      expect(outcome.durationMs, const Duration(minutes: 70).inMilliseconds);
      expect(outcome.endedAt, at(10, 21, 30));
      final List<SegmentRow> segments = await db.select(db.sessionSegments).get();
      expect(segments.map((s) => s.endAt), <int?>[at(10, 20, 40), at(10, 21, 30)]);
      expect(segments.map((s) => s.updatedAt).toSet(), <int>{12345});
      final SessionRow row = await db.select(db.sessions).getSingle();
      expect(row.status, dbconv.SessionStatus.completed);
      expect(row.updatedAt, now);
    });

    test('PAUSED to 10:00 PM extends only the last segment', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.paused,
        segments: <(int, int?)>[
          (at(10, 20), at(10, 20, 40)),
          (at(10, 21), at(10, 21, 30)),
        ],
      );

      final RecoveryOutcome outcome = await repo.recover('s1', at(10, 22));
      expect(outcome.durationMs, const Duration(minutes: 100).inMilliseconds);
      expect(outcome.endedAt, at(10, 22));
      final List<SegmentRow> segments = (await db.select(db.sessionSegments).get())
        ..sort((a, b) => a.startAt.compareTo(b.startAt));
      expect(segments[0].endAt, at(10, 20, 40));
      expect(segments[1].endAt, at(10, 22));
    });

    test('PAUSED to 9:10 PM trims the last segment', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.paused,
        segments: <(int, int?)>[
          (at(10, 20), at(10, 20, 40)),
          (at(10, 21), at(10, 21, 30)),
        ],
      );

      final RecoveryOutcome outcome = await repo.recover('s1', at(10, 21, 10));
      expect(outcome.durationMs, const Duration(minutes: 50).inMilliseconds);
      expect(outcome.endedAt, at(10, 21, 10));
      expect(await db.select(db.sessionSegments).get(), hasLength(2));
      final SegmentRow last = await (db.select(db.sessionSegments)
            ..where((s) => s.id.equals('s1-seg-1')))
          .getSingle();
      expect(last.endAt, at(10, 21, 10));
    });

    test('PAUSED to 8:20 PM drops the second segment', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.paused,
        segments: <(int, int?)>[
          (at(10, 20), at(10, 20, 40)),
          (at(10, 21), at(10, 21, 30)),
        ],
      );

      final RecoveryOutcome outcome = await repo.recover('s1', at(10, 20, 20));
      expect(outcome.durationMs, const Duration(minutes: 20).inMilliseconds);
      expect(outcome.endedAt, at(10, 20, 20));
      final List<SegmentRow> segments = await db.select(db.sessionSegments).get();
      expect(segments, hasLength(1));
      expect(segments.single.id, 's1-seg-0');
      expect(segments.single.endAt, at(10, 20, 20));
    });

    test('RUNNING end in the pause drops the open segment and ends at 8:40 PM',
        () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), at(10, 20, 40)), (at(10, 21), null)],
      );

      final RecoveryOutcome outcome = await repo.recover('s1', at(10, 20, 50));
      expect(outcome.durationMs, const Duration(minutes: 40).inMilliseconds);
      expect(outcome.endedAt, at(10, 20, 40));
      expect(await db.select(db.sessionSegments).get(), hasLength(1));
      final SessionRow row = await db.select(db.sessions).getSingle();
      expect(row.endedAt, at(10, 20, 40));
    });

    test('RUNNING end inside the first segment trims it and drops the open one',
        () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), at(10, 20, 40)), (at(10, 21), null)],
      );

      final RecoveryOutcome outcome = await repo.recover('s1', at(10, 20, 20));
      expect(outcome.durationMs, const Duration(minutes: 20).inMilliseconds);
      expect(outcome.endedAt, at(10, 20, 20));
      final List<SegmentRow> segments = await db.select(db.sessionSegments).get();
      expect(segments, hasLength(1));
      expect(segments.single.endAt, at(10, 20, 20));
    });

    test('an end exactly at the open start keeps the earlier segments', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), at(10, 20, 40)), (at(10, 21), null)],
      );

      final RecoveryOutcome outcome = await repo.recover('s1', at(10, 21));
      expect(outcome.durationMs, const Duration(minutes: 40).inMilliseconds);
      expect(outcome.endedAt, at(10, 20, 40));
    });

    test('the outcome study day follows day_start_minutes', () async {
      await settings.setDayStartMinutes(4 * 60);
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 2),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 2), null)],
      );

      final RecoveryOutcome outcome = await repo.recover('s1', at(10, 3));
      expect(outcome.studyDay, const DateOnly(2026, 11, 9));
    });
  });

  group('recover rejections', () {
    test('E_NOT_FOUND for a missing session', () async {
      await expectLater(
        repo.recover('missing', at(10, 21)),
        throwsA(
          isA<RecoveryException>()
              .having((e) => e.code, 'code', ValidationCode.eNotFound),
        ),
      );
    });

    test('E_SESSION_NOT_ACTIVE for a completed session', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        endedAt: at(10, 21),
        segments: <(int, int?)>[(at(10, 20), at(10, 21))],
      );
      final Map<String, List<String>> before = await dbSnapshot(db);

      await expectLater(
        repo.recover('s1', at(10, 22)),
        throwsA(
          isA<RecoveryException>()
              .having((e) => e.code, 'code', ValidationCode.eSessionNotActive)
              .having(
                (e) => e.message,
                'message',
                'This session is already finished.',
              ),
        ),
      );
      expect(await dbSnapshot(db), before);
    });

    test('E_FUTURE for an end after now and writes nothing', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), null)],
      );
      final Map<String, List<String>> before = await dbSnapshot(db);

      await expectLater(
        repo.recover('s1', now + 1),
        throwsA(
          isA<RecoveryException>()
              .having((e) => e.code, 'code', ValidationCode.eFuture),
        ),
      );
      expect(await dbSnapshot(db), before);
    });

    test('E_END_BEFORE_START for an end at the start and writes nothing', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), null)],
      );
      final Map<String, List<String>> before = await dbSnapshot(db);

      await expectLater(
        repo.recover('s1', at(10, 20)),
        throwsA(
          isA<RecoveryException>()
              .having((e) => e.code, 'code', ValidationCode.eEndBeforeStart),
        ),
      );
      expect(await dbSnapshot(db), before);
    });

    test('E_OVERLAP carries the earliest conflicting range and writes nothing',
        () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), null)],
      );
      await seedSession(
        db,
        id: 'other',
        planId: planId,
        startedAt: at(10, 21),
        endedAt: at(10, 22),
        segments: <(int, int?)>[(at(10, 21), at(10, 22))],
      );
      final Map<String, List<String>> before = await dbSnapshot(db);

      await expectLater(
        repo.recover('s1', at(10, 23)),
        throwsA(
          isA<RecoveryException>()
              .having((e) => e.code, 'code', ValidationCode.eOverlap)
              .having(
                (e) => e.conflict,
                'conflict',
                OccupiedRange(
                  sessionId: 'other',
                  startedAt: at(10, 21),
                  endedAt: at(10, 22),
                ),
              ),
        ),
      );
      expect(await dbSnapshot(db), before);
    });

    test('a touching session does not overlap', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), null)],
      );
      await seedSession(
        db,
        id: 'other',
        planId: planId,
        startedAt: at(10, 21),
        endedAt: at(10, 22),
        segments: <(int, int?)>[(at(10, 21), at(10, 22))],
      );

      final RecoveryOutcome outcome = await repo.recover('s1', at(10, 21));
      expect(outcome.endedAt, at(10, 21));
    });

    test('a second recover is E_SESSION_NOT_ACTIVE and keeps the first result',
        () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(10, 20), null)],
      );
      await repo.recover('s1', at(10, 21));
      final Map<String, List<String>> afterFirst = await dbSnapshot(db);

      await expectLater(
        repo.recover('s1', at(10, 22)),
        throwsA(
          isA<RecoveryException>()
              .having((e) => e.code, 'code', ValidationCode.eSessionNotActive),
        ),
      );
      expect(await dbSnapshot(db), afterFirst);
    });
  });

  group('discard', () {
    test('deletes the active session and its segments', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.paused,
        segments: <(int, int?)>[
          (at(10, 20), at(10, 20, 40)),
          (at(10, 21), at(10, 21, 30)),
        ],
      );
      await seedSession(
        db,
        id: 'other',
        planId: planId,
        startedAt: at(10, 18),
        endedAt: at(10, 19),
        segments: <(int, int?)>[(at(10, 18), at(10, 19))],
      );

      await repo.discard('s1');

      expect(await db.select(db.sessions).get(), hasLength(1));
      expect((await db.select(db.sessions).getSingle()).id, 'other');
      expect(
        await (db.select(db.sessionSegments)
              ..where((s) => s.sessionId.equals('s1')))
            .get(),
        isEmpty,
      );
    });

    test('E_NOT_FOUND for a missing session', () async {
      await expectLater(
        repo.discard('missing'),
        throwsA(
          isA<RecoveryException>()
              .having((e) => e.code, 'code', ValidationCode.eNotFound),
        ),
      );
    });

    test('E_SESSION_NOT_ACTIVE for a completed session and keeps it', () async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        endedAt: at(10, 21),
        segments: <(int, int?)>[(at(10, 20), at(10, 21))],
      );
      final Map<String, List<String>> before = await dbSnapshot(db);

      await expectLater(
        repo.discard('s1'),
        throwsA(
          isA<RecoveryException>()
              .having((e) => e.code, 'code', ValidationCode.eSessionNotActive),
        ),
      );
      expect(await dbSnapshot(db), before);
    });
  });
}