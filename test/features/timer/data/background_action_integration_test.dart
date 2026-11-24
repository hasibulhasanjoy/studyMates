import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show NotificationResponse, NotificationResponseType;
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/database_location.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/features/timer/data/timer_notification_background.dart';
import 'package:studymates/features/timer/data/timer_ui_signal.dart';
import 'package:studymates/features/timer/domain/notification_constants.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/timer_notification_plan.dart';

import '../../../utils/fake_notification_gateway.dart';

class _FakeSignal implements TimerUiSignal {
  int calls = 0;

  @override
  Future<bool> notifyUiIsolate() async {
    calls++;
    return true;
  }
}

class _LoggingDatabase extends AppDatabase {
  _LoggingDatabase(super.e, this.log);

  final List<String> log;

  @override
  Future<void> close() async {
    log.add('close');
    await super.close();
  }
}

int utcMs(int hour, int minute) =>
    DateTime.utc(2026, 11, 10, hour, minute).millisecondsSinceEpoch;

final int t0800 = utcMs(8, 0);
final int t0840 = utcMs(8, 40);
final int t0841 = utcMs(8, 41);
final int t0900 = utcMs(9, 0);
final int t0930 = utcMs(9, 30);

NotificationResponse responseWith(String actionId) => NotificationResponse(
  notificationResponseType: NotificationResponseType.selectedNotificationAction,
  id: NotificationConstants.notificationId,
  actionId: actionId,
  payload: NotificationConstants.payloadOpenTimer,
);

Future<void> deleteTempDir(Directory dir) async {
  try {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  } on FileSystemException {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late Directory dir;
  late File file;
  late String planId;
  late FakeNotificationGateway gateway;
  late _FakeSignal signal;
  late List<String> log;

  AppDatabase openDb() => _LoggingDatabase(openBackgroundExecutor(file), log);

  Future<T> withDb<T>(Future<T> Function(AppDatabase db) body) async {
    final db = openDb();
    await db.doWhenOpened((_) async {});
    try {
      return await body(db);
    } finally {
      await db.close();
    }
  }

  DriftTimerRepository repositoryAt(AppDatabase db, int Function() now) =>
      DriftTimerRepository(db, SettingsRepositoryImpl(db), now);

  Future<void> startRunning() => withDb(
    (db) =>
        repositoryAt(db, () => t0800).start(planId: planId, subjectId: null),
  );

  Future<Session?> activeSession() =>
      withDb((db) => repositoryAt(db, () => t0930).watchActiveSession().first);

  Future<List<Session>> completedSessions() => withDb(
    (db) => repositoryAt(
      db,
      () => t0930,
    ).completedSessionsStartedBetween(0, t0930 + 1),
  );

  BackgroundDeps deps({
    required int tap,
    AppDatabase Function(File file)? openDatabase,
  }) {
    return BackgroundDeps(
      clock: () => tap,
      ensurePlugins: () {},
      resolveDbFile: () async => file,
      openDatabase: openDatabase ?? (File f) => openBackgroundDatabase(f),
      initializeGateway: () async => gateway,
      uiSignal: signal,
      log: log.add,
    );
  }

  Future<void> runAction(String actionId, int tap) =>
      handleBackgroundNotificationAction(
        responseWith(actionId),
        deps(tap: tap),
      );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('studymates_integration');
    file = File('${dir.path}${Platform.pathSeparator}studymates.sqlite');
    gateway = FakeNotificationGateway();
    signal = _FakeSignal();
    log = <String>[];

    final db = openDb();
    await db.doWhenOpened((_) async {});
    planId = (await (db.select(
      db.plans,
    )..where((p) => p.isDefault.equals(true))).getSingle()).id;
    await db.close();
    log.clear();
  });

  tearDown(() async {
    await deleteTempDir(dir);
  });

  test(
    'X1 pause through the background handler uses the UI database file',
    () async {
      await startRunning();

      await runAction(NotificationConstants.actionPause, t0840);

      final session = (await activeSession())!;
      expect(session.status, SessionStatus.paused);
      expect(session.segments.single.endAt, t0840);
      expect(gateway.shown.last, isA<ShowPaused>());
      expect(signal.calls, 1);
    },
  );

  test(
    'X2 stop through the background handler completes the session',
    () async {
      await startRunning();

      await runAction(NotificationConstants.actionStop, t0930);

      expect(await activeSession(), isNull);
      final session = (await completedSessions()).single;
      expect(session.endedAt, t0930);
      expect(session.note, isNull);
      expect(gateway.cancelCount, 1);
      expect(signal.calls, 1);
    },
  );

  test(
    'X3 the background connection opens the same file with the pragmas',
    () async {
      await startRunning();
      await runAction(NotificationConstants.actionPause, t0840);

      await withDb((db) async {
        final mode = await db.customSelect('PRAGMA journal_mode').getSingle();
        final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
        final busy = await db.customSelect('PRAGMA busy_timeout').getSingle();
        expect(mode.data.values.first, 'wal');
        expect(fk.data.values.first, 1);
        expect(busy.data.values.first, 5000);
      });
    },
  );

  test(
    'X4 the handler closes its connection and the file stays writable',
    () async {
      await startRunning();

      await handleBackgroundNotificationAction(
        responseWith(NotificationConstants.actionPause),
        deps(
          tap: t0840,
          openDatabase: (File f) {
            final db = _LoggingDatabase(openBackgroundExecutor(f), log);
            return db;
          },
        ),
      );
      expect(log, contains('close'));

      // A fresh connection can still write: pause the session further.
      await withDb((db) async {
        final repo = repositoryAt(db, () => t0900);
        final stopped = await repo.stop(stopAtMs: t0900);
        expect(stopped.status, SessionStatus.completed);
      });
      // Stop from PAUSED ends at the pause time (the last segment end), not at
      // the stop tap (R4).
      expect((await completedSessions()).single.endedAt, t0840);
    },
  );

  test('X5 setting off: the action still commits but posts nothing', () async {
    await withDb(
      (db) => SettingsRepositoryImpl(db).setShowTimerNotification(false),
    );
    await startRunning();

    await runAction(NotificationConstants.actionPause, t0840);

    expect((await activeSession())!.status, SessionStatus.paused);
    expect(gateway.showCount, 0);
    expect(gateway.cancelCount, greaterThanOrEqualTo(1));
    expect(signal.calls, 1);
  });

  test(
    'X6 two concurrent pause actions: one wins, the other is swallowed',
    () async {
      await startRunning();

      await Future.wait(<Future<void>>[
        runAction(NotificationConstants.actionPause, t0840),
        runAction(NotificationConstants.actionPause, t0841),
      ]);

      final session = (await activeSession())!;
      expect(session.status, SessionStatus.paused);
      expect(session.segments, hasLength(1));
      expect(session.segments.single.endAt, anyOf(t0840, t0841));
      expect(session.segments.single.endAt, isNotNull);
      expect(signal.calls, 2);
      expect(log.where((m) => m.contains('ignored pause')), isNotEmpty);
    },
  );
}
