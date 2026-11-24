import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/features/timer/data/notification_action_runner.dart';
import 'package:studymates/features/timer/data/timer_ui_signal.dart';
import 'package:studymates/features/timer/domain/notification_constants.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';

import '../../../helpers/fake_clock.dart';

class _MockTimerRepository extends Mock implements TimerRepository {}

class _FakeSignal implements TimerUiSignal {
  _FakeSignal([this.log]);

  final List<String>? log;
  int calls = 0;

  @override
  Future<bool> notifyUiIsolate() async {
    calls++;
    log?.add('signal');
    return true;
  }
}

int utcMs(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 11, 10, hour, minute, second).millisecondsSinceEpoch;

final int t0800 = utcMs(8, 0);
final int t0840 = utcMs(8, 40);
final int t0900 = utcMs(9, 0);
final int t0930 = utcMs(9, 30);

Session _session({SessionStatus status = SessionStatus.running}) => Session(
  id: 's1',
  planId: 'p1',
  subjectId: null,
  startedAt: t0800,
  endedAt: null,
  status: status,
  source: SessionSource.timer,
  note: null,
  needsReview: false,
  createdAt: t0800,
  updatedAt: t0800,
  segments: <Segment>[Segment(id: 'g1', startAt: t0800, endAt: null)],
);

void main() {
  late AppDatabase db;
  late SettingsRepositoryImpl settings;
  late FakeClock clock;
  late String planId;
  late String subjectId;
  late List<String> log;
  late _FakeSignal signal;
  late int syncCalls;
  late Future<void> Function(AppDatabase) sync;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepositoryImpl(db);
    clock = FakeClock(t0800);
    log = <String>[];
    signal = _FakeSignal(log);
    syncCalls = 0;
    sync = (AppDatabase _) async {
      syncCalls++;
      log.add('sync');
    };

    final planRow = await (db.select(
      db.plans,
    )..where((p) => p.isDefault.equals(true))).getSingle();
    planId = planRow.id;
    subjectId = 'sub-1';
    await db
        .into(db.subjects)
        .insert(
          SubjectsCompanion.insert(
            id: subjectId,
            planId: planId,
            name: 'English',
            createdAt: 0,
            updatedAt: 0,
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  DriftTimerRepository repositoryAt(int Function() now) =>
      DriftTimerRepository(db, settings, now);

  NotificationActionRunner runner({
    TimerRepositoryFactory? repositoryFactory,
    Future<void> Function(AppDatabase)? withSync,
  }) {
    return NotificationActionRunner(
      db: db,
      repositoryFactory:
          repositoryFactory ?? (int Function() now) => repositoryAt(now),
      sync: withSync ?? sync,
      uiSignal: signal,
      clock: clock.call,
      logger: log.add,
    );
  }

  Future<void> startSession() async {
    clock.now = t0800;
    await repositoryAt(clock.call).start(planId: planId, subjectId: subjectId);
  }

  Future<Session?> activeSession() =>
      repositoryAt(() => t0930).watchActiveSession().first;

  Future<List<Session>> completedSessions() =>
      repositoryAt(() => t0930).completedSessionsStartedBetween(0, t0930 + 1);

  group('valid transitions', () {
    test(
      'R1 pause from RUNNING closes the segment at the tap instant',
      () async {
        await startSession();

        await runner().run(NotificationConstants.actionPause, t0840);

        final session = (await activeSession())!;
        expect(session.status, SessionStatus.paused);
        expect(session.segments, hasLength(1));
        expect(session.segments.single.startAt, t0800);
        expect(session.segments.single.endAt, t0840);
        expect(syncCalls, 1);
        expect(signal.calls, 1);
      },
    );

    test(
      'R2 resume from PAUSED opens a new segment at the tap instant',
      () async {
        await startSession();
        clock.now = t0840;
        await repositoryAt(clock.call).pause();

        await runner().run(NotificationConstants.actionResume, t0900);

        final session = (await activeSession())!;
        expect(session.status, SessionStatus.running);
        expect(session.segments, hasLength(2));
        expect(session.segments[0].startAt, t0800);
        expect(session.segments[0].endAt, t0840);
        expect(session.segments[1].startAt, t0900);
        expect(session.segments[1].endAt, isNull);
        expect(syncCalls, 1);
        expect(signal.calls, 1);
      },
    );

    test(
      'R3 stop from RUNNING uses the tap instant, no note, TIMER source',
      () async {
        await startSession();

        await runner().run(NotificationConstants.actionStop, t0930);

        expect(await activeSession(), isNull);
        final sessions = await completedSessions();
        expect(sessions, hasLength(1));
        final session = sessions.single;
        expect(session.status, SessionStatus.completed);
        expect(session.endedAt, t0930);
        expect(session.note, isNull);
        expect(session.source, SessionSource.timer);
        expect(session.segments.single.startAt, t0800);
        expect(session.segments.single.endAt, t0930);
        expect(syncCalls, 1);
        expect(signal.calls, 1);
      },
    );

    test(
      'R4 stop from PAUSED ends at the pause time, not the tap time',
      () async {
        await startSession();
        clock.now = t0840;
        await repositoryAt(clock.call).pause();

        await runner().run(NotificationConstants.actionStop, t0900);

        final session = (await completedSessions()).single;
        expect(session.status, SessionStatus.completed);
        expect(session.endedAt, t0840);
        expect(session.segments.single.endAt, t0840);
        expect(syncCalls, 1);
        expect(signal.calls, 1);
      },
    );

    test('R5 stop below min_session_seconds still completes (D1)', () async {
      await startSession();
      final tap = t0800 + 1500;

      await runner().run(NotificationConstants.actionStop, tap);

      final session = (await completedSessions()).single;
      expect(session.status, SessionStatus.completed);
      expect(session.endedAt, tap);
      // No short-session notice / discard flow in the background (D1).
    });
  });

  group('stale actions', () {
    test(
      'R6 pause while PAUSED changes nothing but still syncs and signals',
      () async {
        await startSession();
        clock.now = t0840;
        await repositoryAt(clock.call).pause();
        final before = (await activeSession())!;

        await runner().run(NotificationConstants.actionPause, t0900);

        expect(await activeSession(), before);
        expect(syncCalls, 1);
        expect(signal.calls, 1);
        expect(log.where((m) => m.contains('ignored pause')), isNotEmpty);
      },
    );

    test(
      'R7 resume while RUNNING changes nothing but still syncs and signals',
      () async {
        await startSession();
        final before = (await activeSession())!;

        await runner().run(NotificationConstants.actionResume, t0840);

        expect(await activeSession(), before);
        expect(syncCalls, 1);
        expect(signal.calls, 1);
      },
    );

    test('R7 any action with no active session changes nothing', () async {
      for (final action in <String>[
        NotificationConstants.actionPause,
        NotificationConstants.actionResume,
        NotificationConstants.actionStop,
      ]) {
        await runner().run(action, t0840);
      }

      expect(await activeSession(), isNull);
      expect(await completedSessions(), isEmpty);
      expect(syncCalls, 3);
      expect(signal.calls, 3);
    });

    test('R8 unknown or empty action id does nothing at all', () async {
      await startSession();
      final before = (await activeSession())!;

      await runner().run('bogus', t0840);
      await runner().run('', t0840);

      expect(await activeSession(), before);
      expect(syncCalls, 0);
      expect(signal.calls, 0);
      expect(log, isEmpty);
    });
  });

  group('failures are swallowed', () {
    test(
      'R9 unexpected repository error is logged and sync still runs',
      () async {
        final repository = _MockTimerRepository();
        when(() => repository.pause()).thenThrow(StateError('boom'));

        await runner(repositoryFactory: (_) => repository)
            .run(NotificationConstants.actionPause, t0840);

        expect(syncCalls, 1);
        expect(signal.calls, 1);
        expect(
          log.where((m) => m.contains('unexpected pause failure')),
          isNotEmpty,
        );
      },
    );

    test(
      'R10 sync failure is swallowed and the UI is still signalled',
      () async {
        await startSession();

        await runner(
          withSync: (AppDatabase _) async {
            throw StateError('sync boom');
          },
        ).run(NotificationConstants.actionPause, t0840);

        expect((await activeSession())!.status, SessionStatus.paused);
        expect(signal.calls, 1);
        expect(log.where((m) => m.contains('sync failed')), isNotEmpty);
      },
    );
  });

  test(
    'R11 call order is action -> sync -> signal, sync exactly once',
    () async {
      final repository = _MockTimerRepository();
      when(() => repository.pause()).thenAnswer((_) async {
        log.add('action');
        return _session(status: SessionStatus.paused);
      });

      await runner(repositoryFactory: (_) => repository)
          .run(NotificationConstants.actionPause, t0840);

      expect(log, <String>['action', 'sync', 'signal']);
      expect(syncCalls, 1);
      expect(signal.calls, 1);
    },
  );
}
