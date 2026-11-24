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
import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/timer_notification_plan.dart';

import '../../../utils/fake_notification_gateway.dart';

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

class _LoggingDatabase extends AppDatabase {
  _LoggingDatabase(super.e, this.log);

  final List<String> log;

  @override
  Future<void> close() async {
    log.add('close');
    await super.close();
  }
}

const int t0800 = 1762761600000; // 2026-11-10T08:00:00Z
const int t0840 = 1762764000000; // 08:40
const int t0900 = 1762765200000; // 09:00
const int t0930 = 1762767000000; // 09:30

NotificationResponse responseWith(String? actionId) => NotificationResponse(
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
  late FakeNotificationGateway gateway;
  late _FakeSignal signal;
  late List<String> log;
  late String planId;

  AppDatabase openDb() => _LoggingDatabase(openBackgroundExecutor(file), log);

  DriftTimerRepository repositoryAt(AppDatabase db, int Function() now) =>
      DriftTimerRepository(db, SettingsRepositoryImpl(db), now);

  Future<void> startRunning() async {
    final db = openDb();
    await db.doWhenOpened((_) async {});
    await repositoryAt(db, () => t0800).start(planId: planId, subjectId: null);
    await db.close();
    log.clear();
  }

  Future<void> pauseAt(int at) async {
    final db = openDb();
    await db.doWhenOpened((_) async {});
    await repositoryAt(db, () => at).pause();
    await db.close();
    log.clear();
  }

  Future<Session?> activeSession() async {
    final db = openDb();
    await db.doWhenOpened((_) async {});
    final session = await repositoryAt(
      db,
      () => t0930,
    ).watchActiveSession().first;
    await db.close();
    return session;
  }

  Future<List<Session>> completedSessions() async {
    final db = openDb();
    await db.doWhenOpened((_) async {});
    final sessions = await repositoryAt(
      db,
      () => t0930,
    ).completedSessionsStartedBetween(0, t0930 + 1);
    await db.close();
    return sessions;
  }

  BackgroundDeps deps({
    int? tap,
    AppDatabase Function(File file)? openDatabase,
    Future<File> Function()? resolveDbFile,
    Future<NotificationGateway> Function()? initializeGateway,
    BackgroundLogger? logger,
  }) {
    return BackgroundDeps(
      clock: () {
        log.add('clock');
        return tap ?? t0840;
      },
      ensurePlugins: () => log.add('plugins'),
      resolveDbFile:
          resolveDbFile ??
          () async {
            log.add('resolve');
            return file;
          },
      openDatabase:
          openDatabase ??
          (File f) {
            log.add('open');
            return openDb();
          },
      initializeGateway: () async {
        log.add('init');
        final custom = initializeGateway;
        if (custom != null) return custom();
        return gateway;
      },
      uiSignal: signal,
      log: logger ?? log.add,
    );
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('studymates_background');
    file = File('${dir.path}${Platform.pathSeparator}studymates.sqlite');
    gateway = FakeNotificationGateway();
    log = <String>[];
    signal = _FakeSignal(log);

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
    'H1 Pause from RUNNING: correct state, notification, signal, close',
    () async {
      await startRunning();

      await handleBackgroundNotificationAction(
        responseWith(NotificationConstants.actionPause),
        deps(tap: t0840),
      );
      final handlerLog = List<String>.of(log);

      final session = (await activeSession())!;
      expect(session.status, SessionStatus.paused);
      expect(session.segments.single.endAt, t0840);
      expect(gateway.shown, hasLength(1));
      final shown = gateway.shown.single as ShowPaused;
      expect(shown.body, 'Paused · 00:40:00');
      expect(signal.calls, 1);
      expect(handlerLog, <String>[
        'clock',
        'plugins',
        'resolve',
        'open',
        'init',
        'signal',
        'close',
      ]);
    },
  );

  test('H2 Resume from PAUSED opens a segment at the tap instant', () async {
    await startRunning();
    await pauseAt(t0840);

    await handleBackgroundNotificationAction(
      responseWith(NotificationConstants.actionResume),
      deps(tap: t0900),
    );

    final session = (await activeSession())!;
    expect(session.status, SessionStatus.running);
    expect(session.segments, hasLength(2));
    expect(session.segments.last.startAt, t0900);
    expect(session.segments.last.endAt, isNull);
    expect(gateway.shown.single, isA<ShowRunning>());
    expect(signal.calls, 1);
  });

  test('H3 Stop with the app killed completes the session', () async {
    await startRunning();

    await handleBackgroundNotificationAction(
      responseWith(NotificationConstants.actionStop),
      deps(tap: t0930),
    );

    expect(await activeSession(), isNull);
    final session = (await completedSessions()).single;
    expect(session.status, SessionStatus.completed);
    expect(session.endedAt, t0930);
    expect(session.note, isNull);
    expect(gateway.cancelCount, 1);
    expect(gateway.shown, isEmpty);
  });

  test(
    'H4 plain tap or unknown action short-circuits before any I/O',
    () async {
      await startRunning();
      final before = (await activeSession())!;
      log.clear();

      final plainTap = NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        actionId: NotificationConstants.actionPause,
      );
      await handleBackgroundNotificationAction(plainTap, deps());
      await handleBackgroundNotificationAction(responseWith('bogus'), deps());
      await handleBackgroundNotificationAction(responseWith(null), deps());
      await handleBackgroundNotificationAction(responseWith(''), deps());

      final handlerLog = List<String>.of(log);
      expect(handlerLog, isEmpty);
      expect(await activeSession(), before);
      expect(gateway.initializeCount, 0);
      expect(signal.calls, 0);
    },
  );

  test('H5 missing database file: logged, not created, no open', () async {
    final missing = File('${dir.path}${Platform.pathSeparator}missing.sqlite');
    var opened = false;

    await handleBackgroundNotificationAction(
      responseWith(NotificationConstants.actionPause),
      deps(
        resolveDbFile: () async {
          log.add('resolve');
          return missing;
        },
        openDatabase: (File f) {
          opened = true;
          return openDb();
        },
      ),
    );

    expect(opened, isFalse);
    expect(missing.existsSync(), isFalse);
    expect(log.where((m) => m.contains('database missing')), isNotEmpty);
  });

  test('H6 database open failure never escapes', () async {
    await startRunning();
    final before = (await activeSession())!;
    log.clear();

    await handleBackgroundNotificationAction(
      responseWith(NotificationConstants.actionPause),
      deps(openDatabase: (File f) => throw StateError('open boom')),
    );
    final handlerLog = List<String>.of(log);

    expect(await activeSession(), before);
    expect(handlerLog.where((m) => m.contains('action failed')), isNotEmpty);
    expect(signal.calls, 0);
  });

  test(
    'H7 plugin init failure is logged, action skipped, connection closed',
    () async {
      await startRunning();
      final before = (await activeSession())!;
      log.clear();

      await handleBackgroundNotificationAction(
        responseWith(NotificationConstants.actionPause),
        deps(initializeGateway: () async => throw StateError('plugin boom')),
      );

      expect(await activeSession(), before);
      expect(log.where((m) => m.contains('plugin init failed')), isNotEmpty);
      expect(log.last, 'close');
      expect(signal.calls, 0);
    },
  );

  test('H8 setup failures are logged and swallowed', () async {
    await handleBackgroundNotificationAction(
      responseWith(NotificationConstants.actionPause),
      BackgroundDeps(
        clock: () => t0840,
        ensurePlugins: () => throw StateError('registrant boom'),
        log: log.add,
      ),
    );

    expect(log.where((m) => m.contains('action failed')), isNotEmpty);
  });
}
