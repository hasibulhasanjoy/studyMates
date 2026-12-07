import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/core/db/app_database.dart';
import 'package:studymate/core/db/converters.dart' as dbconv;
import 'package:studymate/core/db/tables.dart';
import 'package:studymate/features/plans/domain/repository_exception.dart';
import 'package:studymate/features/settings/data/settings_repository_impl.dart';
import 'package:studymate/features/timer/data/drift_timer_repository.dart';
import 'package:studymate/features/timer/domain/session.dart' as domain;
import 'package:studymate/features/timer/domain/session_duration.dart';
import 'package:studymate/features/timer/domain/timer_exceptions.dart';
import 'package:studymate/features/timer/domain/timer_repository.dart';
import 'package:studymate/features/timer/domain/validation_error.dart';

import '../../../helpers/fake_clock.dart';

int utcMs(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 11, 10, hour, minute, second).millisecondsSinceEpoch;

class IdSeq {
  IdSeq(this._items);
  final List<String> _items;
  int _i = 0;
  String call() => _items[_i++];
}

class DbSnapshot {
  const DbSnapshot({
    required this.sessions,
    required this.segments,
    required this.settings,
  });

  final List<Map<String, Object?>> sessions;
  final List<Map<String, Object?>> segments;
  final List<Map<String, Object?>> settings;

  @override
  bool operator ==(Object other) {
    if (other is! DbSnapshot) return false;
    return _deepEq(sessions, other.sessions) &&
        _deepEq(segments, other.segments) &&
        _deepEq(settings, other.settings);
  }

  @override
  int get hashCode =>
      Object.hash(sessions.length, segments.length, settings.length);

  static bool _deepEq(
    List<Map<String, Object?>> a,
    List<Map<String, Object?>> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].length != b[i].length) return false;
      for (final key in a[i].keys) {
        if (!b[i].containsKey(key)) return false;
        if (a[i][key] != b[i][key]) return false;
      }
    }
    return true;
  }

  @override
  String toString() =>
      'DbSnapshot(sessions: $sessions, segments: $segments, settings: $settings)';
}

Future<DbSnapshot> snapshot(AppDatabase db) async {
  final sessions = await db.select(db.sessions).get();
  final segments = await db.select(db.sessionSegments).get();
  final settings = await db.select(db.settings).get();

  final sessionMaps =
      sessions
          .map(
            (s) => <String, Object?>{
              'id': s.id,
              'planId': s.planId,
              'subjectId': s.subjectId,
              'startedAt': s.startedAt,
              'endedAt': s.endedAt,
              'status': s.status.storedValue,
              'source': s.source.storedValue,
              'note': s.note,
              'needsReview': s.needsReview,
            },
          )
          .toList()
        ..sort((a, b) => (a['id']! as String).compareTo(b['id']! as String));

  final segmentMaps =
      segments
          .map(
            (s) => <String, Object?>{
              'id': s.id,
              'sessionId': s.sessionId,
              'startAt': s.startAt,
              'endAt': s.endAt,
            },
          )
          .toList()
        ..sort((a, b) => (a['id']! as String).compareTo(b['id']! as String));

  final settingMaps =
      settings
          .map((s) => <String, Object?>{'key': s.key, 'value': s.value})
          .toList()
        ..sort((a, b) => (a['key']! as String).compareTo(b['key']! as String));

  return DbSnapshot(
    sessions: sessionMaps,
    segments: segmentMaps,
    settings: settingMaps,
  );
}

Future<String> generalPlanId(AppDatabase db) async {
  final row = await (db.select(
    db.plans,
  )..where((p) => p.isDefault.equals(true))).getSingle();
  return row.id;
}

Future<void> seedSubject(
  AppDatabase db, {
  required String id,
  required String planId,
  required String name,
  int createdAt = 0,
}) async {
  await db
      .into(db.subjects)
      .insert(
        SubjectsCompanion.insert(
          id: id,
          planId: planId,
          name: name,
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );
}

void main() {
  group('DriftTimerRepository', () {
    late AppDatabase db;
    late SettingsRepositoryImpl settings;
    late FakeClock clock;
    late TimerRepository repo;
    late String planId;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.customStatement('PRAGMA foreign_keys = ON');
      settings = SettingsRepositoryImpl(db);
      clock = FakeClock(utcMs(7, 0));
      planId = await generalPlanId(db);
      await seedSubject(db, id: 'sub-1', planId: planId, name: 'English');
    });

    tearDown(() async {
      await db.close();
    });

    TimerRepository repoWithIds(List<String> ids) {
      final seq = IdSeq(ids);
      return DriftTimerRepository(
        db,
        settings,
        clock.call,
        idGenerator: seq.call,
      );
    }

    test('full lifecycle dry run (UI §6.1) yields 100 minutes', () async {
      final t0800 = utcMs(8, 0);
      final t0840 = utcMs(8, 40);
      final t0900 = utcMs(9, 0);
      final t0930 = utcMs(9, 30);
      final t0945 = utcMs(9, 45);
      final t1015 = utcMs(10, 15);

      repo = repoWithIds(['sess-1', 'seg-1', 'seg-2', 'seg-3']);

      clock.now = t0800;
      var s = await repo.start(planId: planId, subjectId: 'sub-1');
      expect(s.status, domain.SessionStatus.running);
      expect(s.startedAt, t0800);
      expect(s.endedAt, isNull);
      expect(s.segments, hasLength(1));
      expect(s.segments.single.startAt, t0800);
      expect(s.segments.single.endAt, isNull);

      clock.now = t0840;
      s = await repo.pause();
      expect(s.status, domain.SessionStatus.paused);
      expect(s.segments.single.endAt, t0840);
      expect(s.endedAt, isNull);

      clock.now = t0900;
      s = await repo.resume();
      expect(s.status, domain.SessionStatus.running);
      expect(s.segments, hasLength(2));
      expect(s.segments[1].startAt, t0900);
      expect(s.segments[1].endAt, isNull);

      clock.now = t0930;
      s = await repo.pause();
      expect(s.status, domain.SessionStatus.paused);
      expect(s.segments[1].endAt, t0930);

      clock.now = t0945;
      s = await repo.resume();
      expect(s.status, domain.SessionStatus.running);
      expect(s.segments, hasLength(3));

      clock.now = t1015;
      s = await repo.stop(stopAt: t1015);
      expect(s.status, domain.SessionStatus.completed);
      expect(s.endedAt, t1015);
      expect(s.segments.map((e) => (e.startAt, e.endAt)).toList(), [
        (t0800, t0840),
        (t0900, t0930),
        (t0945, t1015),
      ]);
      expect(sessionDuration(s.segments, t1015), const Duration(minutes: 100));
    });

    test(
      'stop while paused: ended_at equals pause time and stopAt ignored',
      () async {
        repo = repoWithIds(['sess-1', 'seg-1']);
        clock.now = utcMs(8, 0);
        await repo.start(planId: planId, subjectId: 'sub-1');
        clock.now = utcMs(8, 40);
        await repo.pause();
        clock.now = utcMs(9, 30);
        final stopped = await repo.stop(stopAt: utcMs(9, 30));
        expect(stopped.status, domain.SessionStatus.completed);
        expect(stopped.endedAt, utcMs(8, 40));
        expect(
          sessionDuration(stopped.segments, utcMs(9, 30)),
          const Duration(minutes: 40),
        );
      },
    );

    test('invalid transitions throw and leave database unchanged (snapshot equality)', () async {
      // start: sess-1, seg-1; first resume: seg-2
      repo = repoWithIds(['sess-1', 'seg-1', 'seg-2', 'seg-3']);

      Future<void> expectUnchanged(Future<void> Function() action) async {
        final before = await snapshot(db);
        try {
          await action();
          fail('expected exception');
        } catch (_) {
          // expected
        }
        final after = await snapshot(db);
        expect(after, equals(before));
      }

      await expectUnchanged(repo.pause);
      await expectUnchanged(repo.resume);
      await expectUnchanged(() => repo.stop(stopAt: clock.now));
      await expectUnchanged(repo.discard);

      clock.now = utcMs(8, 0);
      await repo.start(planId: planId, subjectId: 'sub-1');

      // pause while PAUSED: first pause succeeds, second must fail; DB stays
      // in the PAUSED state (unchanged after the failed second pause).
      clock.now = utcMs(8, 30);
      await repo.pause();
      final pausedSnap = await snapshot(db);
      await expectLater(
        repo.pause(),
        throwsA(isA<InvalidTransitionException>()),
      );
      expect(await snapshot(db), equals(pausedSnap));

      // resume while RUNNING: first resume succeeds, second must fail.
      clock.now = utcMs(8, 40);
      await repo.resume();
      final runningSnap = await snapshot(db);
      await expectLater(
        repo.resume(),
        throwsA(isA<InvalidTransitionException>()),
      );
      expect(await snapshot(db), equals(runningSnap));

      // stop after stop: first stop completes, second must fail and not change.
      clock.now = utcMs(9, 0);
      await repo.stop(stopAt: clock.now);
      final afterStop = await snapshot(db);
      await expectLater(
        repo.stop(stopAt: clock.now),
        throwsA(isA<InvalidTransitionException>()),
      );
      expect(await snapshot(db), equals(afterStop));
    });

    test('start while RUNNING throws E_ACTIVE_EXISTS', () async {
      repo = repoWithIds(['sess-1', 'seg-1', 'sess-2', 'seg-2']);
      clock.now = utcMs(8, 0);
      await repo.start(planId: planId, subjectId: 'sub-1');
      final before = await snapshot(db);
      clock.now = utcMs(8, 10);
      await expectLater(
        repo.start(planId: planId, subjectId: 'sub-1'),
        throwsA(
          isA<RepositoryException>().having(
            (e) => e.code,
            'code',
            ValidationCode.eActiveExists,
          ),
        ),
      );
      expect(await snapshot(db), equals(before));
    });

    test('start while PAUSED throws E_ACTIVE_EXISTS', () async {
      repo = repoWithIds(['sess-1', 'seg-1', 'sess-2', 'seg-2']);
      clock.now = utcMs(8, 0);
      await repo.start(planId: planId, subjectId: 'sub-1');
      clock.now = utcMs(8, 20);
      await repo.pause();
      final before = await snapshot(db);
      clock.now = utcMs(8, 30);
      await expectLater(
        repo.start(planId: planId, subjectId: 'sub-1'),
        throwsA(
          isA<RepositoryException>().having(
            (e) => e.code,
            'code',
            ValidationCode.eActiveExists,
          ),
        ),
      );
      expect(await snapshot(db), equals(before));
    });

    test(
      'I7 subject of another plan throws E_SUBJECT_PLAN_MISMATCH and rolls back',
      () async {
        // create another plan
        await db
            .into(db.plans)
            .insert(
              PlansCompanion.insert(
                id: 'plan-other',
                name: 'Other',
                color: 0xFF000000,
                icon: 'book',
                createdAt: 0,
                updatedAt: 0,
              ),
            );
        await seedSubject(
          db,
          id: 'sub-other',
          planId: 'plan-other',
          name: 'OtherSub',
        );

        repo = repoWithIds(['sess-bad', 'seg-bad']);
        // establish known settings state
        await settings.setLastUsed(planId: planId, subjectId: 'sub-1');
        final before = await snapshot(db);
        clock.now = utcMs(8, 0);

        await expectLater(
          repo.start(planId: planId, subjectId: 'sub-other'),
          throwsA(
            isA<RepositoryException>().having(
              (e) => e.code,
              'code',
              ValidationCode.eSubjectPlanMismatch,
            ),
          ),
        );
        final after = await snapshot(db);
        expect(after, equals(before));
        // no orphan session/segment
        expect(after.sessions, isEmpty);
        expect(after.segments, isEmpty);
      },
    );

    test(
      'I6 overlap: completed session containing now throws E_OVERLAP',
      () async {
        // insert a completed session [08:00, 09:00)
        await db
            .into(db.sessions)
            .insert(
              SessionsCompanion.insert(
                id: 'done-1',
                planId: planId,
                subjectId: const Value('sub-1'),
                startedAt: utcMs(8, 0),
                endedAt: Value(utcMs(9, 0)),
                status: dbconv.SessionStatus.completed,
                source: dbconv.SessionSource.timer,
                createdAt: 0,
                updatedAt: 0,
              ),
            );
        await db
            .into(db.sessionSegments)
            .insert(
              SessionSegmentsCompanion.insert(
                id: 'dseg-1',
                sessionId: 'done-1',
                startAt: utcMs(8, 0),
                endAt: Value(utcMs(9, 0)),
                createdAt: 0,
                updatedAt: 0,
              ),
            );

        repo = repoWithIds(['sess-1', 'seg-1']);
        clock.now = utcMs(8, 30); // inside [08:00, 09:00)
        final before = await snapshot(db);
        await expectLater(
          repo.start(planId: planId, subjectId: 'sub-1'),
          throwsA(
            isA<RepositoryException>().having(
              (e) => e.code,
              'code',
              ValidationCode.eOverlap,
            ),
          ),
        );
        expect(await snapshot(db), equals(before));
      },
    );

    test(
      'settings: start stores last plan/subject; null subject clears',
      () async {
        repo = repoWithIds(['sess-1', 'seg-1', 'sess-2', 'seg-2', 'seg-3']);
        clock.now = utcMs(8, 0);
        await repo.start(planId: planId, subjectId: 'sub-1');
        expect((await settings.read()).lastPlanId, planId);
        expect((await settings.read()).lastSubjectId, 'sub-1');

        clock.now = utcMs(9, 0);
        await repo.stop(stopAt: utcMs(9, 0));
        clock.now = utcMs(10, 0);
        await repo.start(planId: planId); // no subject
        expect((await settings.read()).lastPlanId, planId);
        expect((await settings.read()).lastSubjectId, isNull);
      },
    );

    test(
      'stop validations: stopAt before open start throws and DB unchanged',
      () async {
        repo = repoWithIds(['sess-1', 'seg-1']);
        clock.now = utcMs(8, 0);
        await repo.start(planId: planId, subjectId: 'sub-1');
        final before = await snapshot(db);
        await expectLater(
          repo.stop(stopAt: utcMs(7, 50)),
          throwsA(
            isA<RepositoryException>().having(
              (e) => e.code,
              'code',
              ValidationCode.eEndBeforeStart,
            ),
          ),
        );
        expect(await snapshot(db), equals(before));
      },
    );

    test(
      'stop validations: stopAt in future throws and DB unchanged',
      () async {
        repo = repoWithIds(['sess-1', 'seg-1']);
        clock.now = utcMs(8, 0);
        await repo.start(planId: planId, subjectId: 'sub-1');
        clock.now = utcMs(8, 10);
        final before = await snapshot(db);
        await expectLater(
          repo.stop(stopAt: utcMs(8, 20)),
          throwsA(
            isA<RepositoryException>().having(
              (e) => e.code,
              'code',
              ValidationCode.eFuture,
            ),
          ),
        );
        expect(await snapshot(db), equals(before));
      },
    );

    test('note: 280 chars saved; 281 throws', () async {
      repo = repoWithIds(['sess-1', 'seg-1', 'sess-2', 'seg-2']);
      clock.now = utcMs(8, 0);
      await repo.start(planId: planId, subjectId: 'sub-1');
      clock.now = utcMs(8, 30);
      final note280 = 'n' * 280;
      final stopped = await repo.stop(stopAt: utcMs(8, 30), note: note280);
      expect(stopped.note, note280);

      clock.now = utcMs(9, 0);
      await repo.start(planId: planId, subjectId: 'sub-1');
      clock.now = utcMs(9, 10);
      final before = await snapshot(db);
      await expectLater(
        repo.stop(stopAt: utcMs(9, 10), note: 'x' * 281),
        throwsA(isA<ArgumentError>()),
      );
      expect(await snapshot(db), equals(before));
    });

    test(
      'discard removes session and segments, watchActiveSession emits null',
      () async {
        repo = repoWithIds(['sess-1', 'seg-1']);
        clock.now = utcMs(8, 0);
        await repo.start(planId: planId, subjectId: 'sub-1');

        final emissions = <domain.Session?>[];
        final sub = repo.watchActiveSession().listen(emissions.add);
        await pumpEventQueue();

        await repo.discard();
        await pumpEventQueue();

        final rows = await db.select(db.sessions).get();
        final segRows = await db.select(db.sessionSegments).get();
        expect(rows, isEmpty);
        expect(segRows, isEmpty);
        expect(emissions.last, isNull);
        await sub.cancel();
      },
    );

    test('watchActiveSession emits null, then session after start, then updates after pause/resume', () async {
      repo = repoWithIds(['sess-1', 'seg-1', 'seg-2']);
      clock.now = utcMs(8, 0);

      final stream = repo.watchActiveSession();
      final expectation = expectLater(
        stream,
        emitsInOrder([
          isNull,
          isA<domain.Session>().having(
            (s) => s.status,
            'status',
            domain.SessionStatus.running,
          ),
          isA<domain.Session>().having(
            (s) => s.status,
            'status',
            domain.SessionStatus.paused,
          ),
          isA<domain.Session>().having(
            (s) => s.status,
            'status',
            domain.SessionStatus.running,
          ),
        ]),
      );

      await pumpEventQueue();
      await repo.start(planId: planId, subjectId: 'sub-1');
      clock.now = utcMs(8, 20);
      await repo.pause();
      clock.now = utcMs(8, 30);
      await repo.resume();
      await expectation;
    });

    test('range query: completed sessions in [from,to), boundaries, active excluded', () async {
      repo = repoWithIds([
        's1', 'g1', // at from
        's2', 'g2', // inside
        's3', 'g3', // at to
        's4', 'g4', // active
      ]);

      Future<void> makeCompleted(
        String sid,
        String gid,
        int start,
        int end,
      ) async {
        final seq = IdSeq([sid, gid]);
        final r = DriftTimerRepository(
          db,
          settings,
          clock.call,
          idGenerator: seq.call,
        );
        clock.now = start;
        await r.start(planId: planId, subjectId: 'sub-1');
        clock.now = end;
        await r.stop(stopAt: end);
      }

      await makeCompleted('s1', 'g1', utcMs(8, 0), utcMs(8, 10)); // at from
      await makeCompleted('s2', 'g2', utcMs(9, 0), utcMs(9, 10)); // inside
      await makeCompleted('s3', 'g3', utcMs(10, 0), utcMs(10, 10)); // at to

      // active session (should not be returned)
      final activeSeq = IdSeq(['s4', 'g4']);
      final activeRepo = DriftTimerRepository(
        db,
        settings,
        clock.call,
        idGenerator: activeSeq.call,
      );
      clock.now = utcMs(9, 30);
      await activeRepo.start(planId: planId, subjectId: 'sub-1');

      final from = utcMs(8, 0);
      final to = utcMs(10, 0);
      final list = await repo.completedSessionsStartedBetween(from, to);
      expect(list.map((s) => s.id).toList(), ['s1', 's2']);
      for (final s in list) {
        expect(s.status, domain.SessionStatus.completed);
        final starts = s.segments.map((e) => e.startAt).toList();
        final sorted = [...starts]..sort();
        expect(starts, sorted);
      }

      // watch variant re-emits after a new session is stopped
      final emissions = <List<domain.Session>>[];
      final sub = repo
          .watchCompletedSessionsStartedBetween(from, to)
          .listen(emissions.add);
      await pumpEventQueue();
      expect(emissions.last.map((s) => s.id), containsAll(['s1', 's2']));

      // stop the active one at 9:40 -> started 9:30 inside range, should appear
      clock.now = utcMs(9, 40);
      await activeRepo.stop(stopAt: utcMs(9, 40));
      await pumpEventQueue();
      expect(emissions.last.map((s) => s.id), contains('s4'));

      await sub.cancel();
    });

    test(
      'restart restore: temp-file DB keeps active session across reopen',
      () async {
        driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
        final dir = await Directory.systemTemp.createTemp('studymate_t11_');
        final file = File('${dir.path}${Platform.pathSeparator}timer.db');
        try {
          var fileDb = AppDatabase(NativeDatabase(file));
          await fileDb.customStatement('PRAGMA foreign_keys = ON');
          final fileSettings = SettingsRepositoryImpl(fileDb);
          final fileClock = FakeClock(utcMs(8, 0));
          final filePlanId = await generalPlanId(fileDb);
          await seedSubject(
            fileDb,
            id: 'sub-1',
            planId: filePlanId,
            name: 'English',
          );
          final startSeq = IdSeq(['sess-1', 'seg-1', 'seg-2']);
          var fileRepo = DriftTimerRepository(
            fileDb,
            fileSettings,
            fileClock.call,
            idGenerator: startSeq.call,
          );

          fileClock.now = utcMs(8, 0);
          await fileRepo.start(planId: filePlanId, subjectId: 'sub-1');
          fileClock.now = utcMs(8, 20);
          await fileRepo.pause();
          fileClock.now = utcMs(8, 30);
          await fileRepo.resume();

          await fileDb.close();

          fileDb = AppDatabase(NativeDatabase(file));
          await fileDb.customStatement('PRAGMA foreign_keys = ON');
          final reopenedSettings = SettingsRepositoryImpl(fileDb);
          final reopenClock = FakeClock(utcMs(9, 0));
          fileRepo = DriftTimerRepository(
            fileDb,
            reopenedSettings,
            reopenClock.call,
          );

          final active = await fileRepo.watchActiveSession().first;
          expect(active, isNotNull);
          expect(active!.status, domain.SessionStatus.running);
          expect(active.segments, hasLength(2));
          expect(active.segments[0].startAt, utcMs(8, 0));
          expect(active.segments[0].endAt, utcMs(8, 20));
          expect(active.segments[1].startAt, utcMs(8, 30));
          expect(active.segments[1].endAt, isNull);
          expect(
            sessionDuration(active.segments, utcMs(9, 0)),
            const Duration(minutes: 50),
          );
          await fileDb.close();
        } finally {
          driftRuntimeOptions.dontWarnAboutMultipleDatabases = false;
          try {
            if (dir.existsSync()) dir.deleteSync(recursive: true);
          } on FileSystemException {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            if (dir.existsSync()) dir.deleteSync(recursive: true);
          }
        }
      },
    );

    test('status/segments mismatch row throws StateError on load', () async {
      // corrupted row: RUNNING but no open segment
      await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              id: 'bad-1',
              planId: planId,
              subjectId: const Value('sub-1'),
              startedAt: utcMs(8, 0),
              endedAt: const Value.absent(),
              status: dbconv.SessionStatus.running,
              source: dbconv.SessionSource.timer,
              createdAt: 0,
              updatedAt: 0,
            ),
          );
      await db
          .into(db.sessionSegments)
          .insert(
            SessionSegmentsCompanion.insert(
              id: 'bseg-1',
              sessionId: 'bad-1',
              startAt: utcMs(8, 0),
              endAt: Value(utcMs(8, 30)),
              createdAt: 0,
              updatedAt: 0,
            ),
          );

      repo = DriftTimerRepository(db, settings, clock.call);
      await expectLater(
        repo.watchActiveSession().first,
        throwsA(isA<StateError>()),
      );
    });
  });

  group('start validation order (timer flow)', () {
    late AppDatabase db;
    late SettingsRepositoryImpl settings;
    late FakeClock clock;
    late TimerRepository repo;
    late String planId;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.customStatement('PRAGMA foreign_keys = ON');
      settings = SettingsRepositoryImpl(db);
      clock = FakeClock(utcMs(8, 0));
      planId = await generalPlanId(db);
      await seedSubject(db, id: 'sub-1', planId: planId, name: 'English');
      await db
          .into(db.plans)
          .insert(
            PlansCompanion.insert(
              id: 'plan-other',
              name: 'Other',
              color: 0xFF000000,
              icon: 'book',
              createdAt: 0,
              updatedAt: 0,
            ),
          );
      await seedSubject(
        db,
        id: 'sub-other',
        planId: 'plan-other',
        name: 'OtherSub',
      );
      repo = DriftTimerRepository(
        db,
        settings,
        clock.call,
        idGenerator: IdSeq(<String>[
          for (int i = 0; i < 8; i++) ...<String>['sess-$i', 'seg-$i'],
        ]).call,
      );
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> archivePlan(String id) =>
        (db.update(db.plans)..where((Plans p) => p.id.equals(id))).write(
          const PlansCompanion(isArchived: Value<bool>(true)),
        );

    Future<void> archiveSubject(String id) =>
        (db.update(db.subjects)..where((Subjects s) => s.id.equals(id)))
            .write(const SubjectsCompanion(isArchived: Value<bool>(true)));

    Matcher throwsCode(ValidationCode code) => throwsA(
      isA<RepositoryException>().having((e) => e.code, 'code', code),
    );

    test('a subject of another plan is E_SUBJECT_PLAN_MISMATCH', () async {
      final DbSnapshot before = await snapshot(db);
      await expectLater(
        repo.start(planId: planId, subjectId: 'sub-other'),
        throwsCode(ValidationCode.eSubjectPlanMismatch),
      );
      expect(await snapshot(db), equals(before));
    });

    test('an archived plan is E_PLAN_ARCHIVED and writes nothing', () async {
      await archivePlan(planId);
      final DbSnapshot before = await snapshot(db);
      await expectLater(
        repo.start(planId: planId, subjectId: 'sub-1'),
        throwsCode(ValidationCode.ePlanArchived),
      );
      await expectLater(
        repo.start(planId: planId),
        throwsCode(ValidationCode.ePlanArchived),
      );
      expect(await snapshot(db), equals(before));
    });

    test('an archived subject is E_SUBJECT_ARCHIVED and writes nothing',
        () async {
      await archiveSubject('sub-1');
      final DbSnapshot before = await snapshot(db);
      await expectLater(
        repo.start(planId: planId, subjectId: 'sub-1'),
        throwsCode(ValidationCode.eSubjectArchived),
      );
      expect(await snapshot(db), equals(before));
    });

    test('archiving blocks new sessions but keeps existing history', () async {
      clock.now = utcMs(8, 0);
      final domain.Session first = await repo.start(
        planId: planId,
        subjectId: 'sub-1',
      );
      clock.now = utcMs(8, 30);
      final domain.Session done = await repo.stop(stopAt: utcMs(8, 30));
      expect(done.status, domain.SessionStatus.completed);

      await archivePlan(planId);
      await archiveSubject('sub-1');

      await expectLater(
        repo.start(planId: planId, subjectId: 'sub-1'),
        throwsCode(ValidationCode.ePlanArchived),
      );

      // The stored session still reads back through the normal queries.
      final List<domain.Session> history = await repo
          .completedSessionsStartedBetween(utcMs(7, 0), utcMs(9, 0));
      expect(history.map((s) => s.id), <String>[first.id]);
      expect(history.single.planId, planId);
      expect(history.single.subjectId, 'sub-1');
    });

    test('a missing plan is E_NOT_FOUND', () async {
      await expectLater(
        repo.start(planId: 'gone'),
        throwsCode(ValidationCode.eNotFound),
      );
    });

    test('a missing subject is E_NOT_FOUND', () async {
      await expectLater(
        repo.start(planId: planId, subjectId: 'gone'),
        throwsCode(ValidationCode.eNotFound),
      );
    });

    test('target errors take precedence over E_ACTIVE_EXISTS', () async {
      // Same precedence as createManualSession: target errors beat I1.
      clock.now = utcMs(8, 0);
      await repo.start(planId: planId, subjectId: 'sub-1');
      final List<domain.Session?> active = <domain.Session?>[];
      final sub = repo.watchActiveSession().listen(active.add);
      await pumpEventQueue();

      await expectLater(
        repo.start(planId: 'gone'),
        throwsCode(ValidationCode.eNotFound),
      );
      await expectLater(
        repo.start(planId: planId, subjectId: 'sub-other'),
        throwsCode(ValidationCode.eSubjectPlanMismatch),
      );
      expect(active.single, isNotNull);
      await sub.cancel();
    });

    test('an archived plan takes precedence over E_ACTIVE_EXISTS', () async {
      await archivePlan(planId);
      clock.now = utcMs(8, 0);
      await repo.start(planId: 'plan-other', subjectId: 'sub-other');
      await expectLater(
        repo.start(planId: planId, subjectId: 'sub-1'),
        throwsCode(ValidationCode.ePlanArchived),
      );
    });
  });
}
