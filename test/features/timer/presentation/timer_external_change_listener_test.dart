import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart';
import 'package:studymates/core/db/database_location.dart';
import 'package:studymates/features/timer/data/timer_ui_signal.dart';
import 'package:studymates/features/timer/presentation/timer_external_change_listener.dart';

class FakeSignalHost implements TimerUiSignalHost {
  final StreamController<void> _controller = StreamController<void>.broadcast();
  bool disposed = false;

  @override
  Stream<void> get changes => _controller.stream;

  void emit() => _controller.add(null);

  @override
  void dispose() {
    disposed = true;
    _controller.close();
  }
}

class FakeNameServer implements TimerNameServer {
  final Map<String, SendPort> ports = <String, SendPort>{};

  @override
  SendPort? lookupPort(String name) => ports[name];

  @override
  bool registerPort(SendPort port, String name) {
    if (ports.containsKey(name)) return false;
    ports[name] = port;
    return true;
  }

  @override
  bool removePort(String name) => ports.remove(name) != null;
}

Future<void> deleteTempDir(Directory dir) async {
  try {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  } on FileSystemException {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

Future<void> waitUntil(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 2));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('condition not met within 2s');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets('L1 a background signal refreshes once', (tester) async {
    final host = FakeSignalHost();
    var refreshes = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: TimerExternalChangeListener(
          refresh: () => refreshes++,
          signalHostFactory: () => host,
          child: const SizedBox(),
        ),
      ),
    );

    host.emit();
    await tester.pump();

    expect(refreshes, 1);
  });

  testWidgets('L2 resume refreshes, other lifecycle states do not', (
    tester,
  ) async {
    final host = FakeSignalHost();
    var refreshes = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: TimerExternalChangeListener(
          refresh: () => refreshes++,
          signalHostFactory: () => host,
          child: const SizedBox(),
        ),
      ),
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(refreshes, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(refreshes, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(refreshes, 2);
  });

  testWidgets('L3 dispose removes the signal registration', (tester) async {
    final nameServer = FakeNameServer();
    final host = TimerUiSignalPort(nameServer: nameServer);

    await tester.pumpWidget(
      ProviderScope(
        child: TimerExternalChangeListener(
          refresh: () {},
          signalHostFactory: () => host,
          child: const SizedBox(),
        ),
      ),
    );
    expect(nameServer.lookupPort(timerUiSignalPortName), isNotNull);

    await tester.pumpWidget(const SizedBox());

    expect(nameServer.lookupPort(timerUiSignalPortName), isNull);
  });

  test('L4 a write from another connection is seen after a refresh', () async {
    final dir = await Directory.systemTemp.createTemp('studymates_listener');
    final file = File('${dir.path}${Platform.pathSeparator}studymates.sqlite');
    final dbA = AppDatabase(openBackgroundExecutor(file));
    final dbB = AppDatabase(openBackgroundExecutor(file));
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(dbA)],
    );
    StreamSubscription<List<SessionRow>>? subscription;

    try {
      await dbA.doWhenOpened((_) async {});
      await dbB.doWhenOpened((_) async {});
      final planId = (await (dbA.select(
        dbA.plans,
      )..where((p) => p.isDefault.equals(true))).getSingle()).id;

      final events = <List<SessionRow>>[];
      subscription = dbA.select(dbA.sessions).watch().listen(events.add);
      await waitUntil(() => events.isNotEmpty);
      final initialCount = events.length;

      // A committed write on the other connection's isolate does not reach
      // dbA's Drift streams by itself.
      await dbB
          .into(dbB.sessions)
          .insert(
            SessionsCompanion.insert(
              id: 'from-background',
              planId: planId,
              startedAt: 1000,
              endedAt: const Value(2000),
              status: SessionStatus.completed,
              source: SessionSource.timer,
              createdAt: 1000,
              updatedAt: 2000,
            ),
          );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(events.length, initialCount);

      // This is exactly what TimerExternalChangeListener does on a signal or
      // on resume (L1/L2 verify the wiring to this provider).
      container.read(timerExternalRefreshProvider)();

      await waitUntil(
        () => events.any(
          (rows) => rows.any((row) => row.id == 'from-background'),
        ),
      );
    } finally {
      container.dispose();
      await subscription?.cancel();
      await dbA.close();
      await dbB.close();
      await deleteTempDir(dir);
    }
  });
}
