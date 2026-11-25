@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/features/recovery/domain/auto_stop.dart';
import 'package:studymates/features/recovery/domain/recovery_repository.dart';
import 'package:studymates/features/recovery/presentation/providers/launch_sequence_controller.dart';
import 'package:studymates/features/recovery/presentation/providers/pending_session_providers.dart';
import 'package:studymates/features/recovery/presentation/providers/recovery_providers.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/db/db_test_utils.dart';
import '../../../../helpers/fake_clock.dart';
import '../../../../support/session_seed.dart';
import '../../../../support/test_timeouts.dart' as timeouts;
import '../../../../support/tz_zone_rules.dart';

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

final int launchNow = at(11, 7);

Session running({
  String id = 's1',
  int startedAt = 0,
  required List<Segment> segments,
}) {
  return Session(
    id: id,
    planId: 'p1',
    subjectId: null,
    startedAt: startedAt,
    endedAt: null,
    status: SessionStatus.running,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: startedAt,
    updatedAt: startedAt,
    segments: segments,
  );
}

final class _RecordingRecoveryRepository implements RecoveryRepository {
  _RecordingRecoveryRepository(this.order);

  final List<String> order;
  AutoStopResult result = const AutoStopNotApplied();
  Object? error;
  Completer<void>? gate;
  void Function()? onAutoStop;
  int autoStopCalls = 0;
  int? lastHours;

  @override
  Future<AutoStopResult> autoStopExpiredSession({
    required int autoStopHours,
  }) async {
    autoStopCalls++;
    lastHours = autoStopHours;
    order.add('auto-stop');
    onAutoStop?.call();
    final Completer<void>? pending = gate;
    if (pending != null) await pending.future;
    if (error != null) throw error!;
    return result;
  }

  @override
  Future<void> discard(String sessionId) async => throw UnimplementedError();

  @override
  Future<RecoveryOutcome> recover(String sessionId, int endAt) async =>
      throw UnimplementedError();

  @override
  Stream<RecoverySessionDetails?> watch(String sessionId) =>
      const Stream<RecoverySessionDetails?>.empty();
}

ProviderContainer _fakeContainer({
  required AppDatabase db,
  required Stream<Session?> sessions,
  required _RecordingRecoveryRepository recovery,
  required List<String> order,
  required List<String> logs,
  required List<LaunchSequenceStatus> states,
}) {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      activeSessionProvider.overrideWith((Ref ref) {
        order.add('restore');
        return sessions;
      }),
      settingsRepositoryProvider.overrideWithValue(SettingsRepositoryImpl(db)),
      recoveryRepositoryProvider.overrideWithValue(recovery),
      pendingSessionRefreshProvider.overrideWithValue(() {
        order.add('pending');
      }),
      launchSequenceLoggerProvider.overrideWithValue(logs.add),
    ],
  );
  addTearDown(container.dispose);
  container.listen(launchSequenceControllerProvider, (previous, next) {
    states.add(next);
  });
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(tzdata.initializeTimeZones);

  group('sequence order', () {
    late AppDatabase db;
    late StreamController<Session?> sessions;
    late _RecordingRecoveryRepository recovery;
    late List<String> order;
    late List<String> logs;
    late List<LaunchSequenceStatus> states;
    late ProviderContainer container;

    setUp(() async {
      db = openMemoryDb();
      final SettingsRepositoryImpl settings = SettingsRepositoryImpl(db);
      await settings.setAutoStopHours(4);
      sessions = StreamController<Session?>(sync: true);
      // Registered before the container so teardown disposes the container
      // (which cancels the only stream subscription) before closing it.
      addTearDown(sessions.close);
      order = <String>[];
      logs = <String>[];
      states = <LaunchSequenceStatus>[];
      recovery = _RecordingRecoveryRepository(order);
      container = _fakeContainer(
        db: db,
        sessions: sessions.stream,
        recovery: recovery,
        order: order,
        logs: logs,
        states: states,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('restore, then auto-stop, then pending refresh', () async {
      recovery.result = AutoStopApplied(sessionId: 's1', endedAtMs: 1);
      recovery.onAutoStop = () => sessions.add(null);

      final Future<void> run = container
          .read(launchSequenceControllerProvider.notifier)
          .run(LaunchTrigger.launch);
      sessions.add(
        running(
          segments: <Segment>[
            Segment(id: 'a', startAt: 0, endAt: null),
          ],
        ),
      );
      await timeouts.within(run);

      expect(order, <String>['restore', 'auto-stop', 'pending']);
      expect(states, <LaunchSequenceStatus>[
        LaunchSequenceStatus.running,
        LaunchSequenceStatus.done,
      ]);
      expect(recovery.lastHours, 4);
      expect(logs, isEmpty);
    });

    test('auto-stop off still refreshes pending', () async {
      await SettingsRepositoryImpl(db).setAutoStopHours(0);

      final Future<void> run = container
          .read(launchSequenceControllerProvider.notifier)
          .run(LaunchTrigger.launch);
      sessions.add(
        running(
          segments: <Segment>[
            Segment(id: 'a', startAt: 0, endAt: null),
          ],
        ),
      );
      await timeouts.within(run);

      expect(order, <String>['restore', 'pending']);
      expect(recovery.autoStopCalls, 0);
      expect(states.last, LaunchSequenceStatus.done);
    });

    test('a step-2 error is logged and step 3 still runs', () async {
      recovery.error = StateError('boom');

      final Future<void> run = container
          .read(launchSequenceControllerProvider.notifier)
          .run(LaunchTrigger.resume);
      sessions.add(
        running(
          segments: <Segment>[
            Segment(id: 'a', startAt: 0, endAt: null),
          ],
        ),
      );
      await timeouts.within(run);

      expect(order, <String>['restore', 'auto-stop', 'pending']);
      expect(states.last, LaunchSequenceStatus.done);
      expect(logs, hasLength(1));
      expect(logs.single, contains('auto-stop'));
      expect(logs.single, contains('boom'));
    });

    test('reads auto_stop_hours fresh on every run', () async {
      sessions.add(
        running(
          segments: <Segment>[
            Segment(id: 'a', startAt: 0, endAt: null),
          ],
        ),
      );
      final LaunchSequenceController controller = container.read(
        launchSequenceControllerProvider.notifier,
      );
      await timeouts.within(controller.run(LaunchTrigger.launch));
      expect(recovery.lastHours, 4);

      await SettingsRepositoryImpl(db).setAutoStopHours(12);
      await timeouts.within(controller.run(LaunchTrigger.resume));
      expect(recovery.lastHours, 12);
    });

    test('coalesces rapid triggers into at most two sequences (D12)', () async {
      recovery.gate = Completer<void>();
      final LaunchSequenceController controller = container.read(
        launchSequenceControllerProvider.notifier,
      );
      final Future<void> first = controller.run(LaunchTrigger.launch);
      sessions.add(
        running(
          segments: <Segment>[
            Segment(id: 'a', startAt: 0, endAt: null),
          ],
        ),
      );
      await pumpEventQueue(times: 40);
      expect(recovery.autoStopCalls, 1);

      controller.run(LaunchTrigger.resume);
      controller.run(LaunchTrigger.resume);
      recovery.gate!.complete();
      recovery.gate = null;
      await timeouts.within(first);

      expect(recovery.autoStopCalls, 2);
      expect(states.last, LaunchSequenceStatus.done);
    });
  });

  group('dry runs through the real providers', () {
    late AppDatabase db;
    late String planId;
    late SettingsRepositoryImpl settings;
    late FakeClock clock;
    late ProviderContainer container;

    setUp(() async {
      db = openMemoryDb();
      planId = await defaultPlanId(db);
      settings = SettingsRepositoryImpl(db);
      clock = FakeClock(launchNow);
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock.call),
          zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
          pendingTickProvider.overrideWith(
            (Ref ref) => Stream<int>.value(clock()),
          ),
        ],
      );
      addTearDown(container.dispose);
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> seedDryRun() async {
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(10, 20),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[
          (at(10, 20), at(10, 20, 40)),
          (at(10, 21), null),
        ],
      );
    }

    Future<LaunchSequenceStatus> runLaunch() async {
      final LaunchSequenceController controller = container.read(
        launchSequenceControllerProvider.notifier,
      );
      await timeouts.within(controller.run(LaunchTrigger.launch));
      return container.read(launchSequenceControllerProvider);
    }

    test('dry run H: auto-stop wins and the banner is never shown', () async {
      await settings.setAutoStopHours(4);
      await settings.setUnfinishedThresholdHours(8);
      await seedDryRun();

      final LaunchSequenceController controller = container.read(
        launchSequenceControllerProvider.notifier,
      );
      final Future<void> run = controller.run(LaunchTrigger.launch);
      final List<PendingSessionInfo?> seen = <PendingSessionInfo?>[];
      final ProviderSubscription<PendingSessionInfo?> sub = container.listen(
        pendingSessionProvider,
        (previous, next) => seen.add(next),
      );
      addTearDown(sub.close);
      await timeouts.within(run);

      expect(container.read(launchSequenceControllerProvider),
          LaunchSequenceStatus.done);
      expect(seen.whereType<PendingSessionInfo>(), isEmpty,
          reason: 'the pending banner must never be shown');
      expect(container.read(pendingSessionProvider), isNull);

      final SessionRow session = await (db.select(db.sessions)
            ..where((r) => r.id.equals('s1')))
          .getSingle();
      expect(session.status, dbconv.SessionStatus.completed);
      expect(session.endedAt, at(11, 1));
      expect(session.needsReview, isTrue);
    });

    test('dry run D: a limit above the threshold leaves the banner', () async {
      await settings.setAutoStopHours(12);
      await settings.setUnfinishedThresholdHours(8);
      await seedDryRun();

      expect(await runLaunch(), LaunchSequenceStatus.done);

      final SessionRow session = await (db.select(db.sessions)
            ..where((r) => r.id.equals('s1')))
          .getSingle();
      expect(session.status, dbconv.SessionStatus.running);
      expect(session.endedAt, isNull);
      expect(
        container.read(pendingSessionProvider),
        PendingSessionInfo(sessionId: 's1', startedAtMs: at(10, 20)),
      );
    });

    test('dry run F: a pending PAUSED session is not auto-stopped', () async {
      await settings.setAutoStopHours(4);
      await settings.setUnfinishedThresholdHours(8);
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(9, 0),
        status: dbconv.SessionStatus.paused,
        segments: <(int, int?)>[(at(9, 0), at(9, 1))],
      );
      final Map<String, List<String>> before = await snapshotDatabase(db);

      expect(await runLaunch(), LaunchSequenceStatus.done);

      expect(await snapshotDatabase(db), before);
      final PendingSessionInfo? pending = container.read(
        pendingSessionProvider,
      );
      expect(pending, isNotNull);
      expect(pending!.sessionId, 's1');
    });

    test('dry run G: a fresh session stays silent', () async {
      await settings.setAutoStopHours(4);
      await settings.setUnfinishedThresholdHours(8);
      await seedSession(
        db,
        id: 's1',
        planId: planId,
        startedAt: at(11, 6, 50),
        status: dbconv.SessionStatus.running,
        segments: <(int, int?)>[(at(11, 6, 50), null)],
      );

      expect(await runLaunch(), LaunchSequenceStatus.done);

      expect(container.read(pendingSessionProvider), isNull);
      final SessionRow session = await (db.select(db.sessions)
            ..where((r) => r.id.equals('s1')))
          .getSingle();
      expect(session.status, dbconv.SessionStatus.running);
    });
  });
}