import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/domain/session.dart' as domain;
import 'package:studymates/features/timer/domain/tap_destination.dart';
import 'package:studymates/features/timer/domain/timer_notification_plan.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';
import 'package:studymates/features/timer/presentation/providers/timer_notification_coordinator.dart';

import '../../../../helpers/fake_clock.dart';
import '../../../../utils/fake_notification_gateway.dart';

int utcMs(int hour, int minute) =>
    DateTime.utc(2026, 11, 10, hour, minute).millisecondsSinceEpoch;

const NotificationPermissionStatus _granted = NotificationPermissionStatus(
  granted: true,
  runtimePermissionApplies: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late SettingsRepositoryImpl settings;
  late FakeClock clock;
  late FakeNotificationGateway gateway;
  late ProviderContainer container;
  late ProviderSubscription<void> coordinatorSub;
  late List<TapDestination> taps;
  late String planId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.customStatement('PRAGMA foreign_keys = ON');
    settings = SettingsRepositoryImpl(db);
    clock = FakeClock(utcMs(8, 0));
    taps = <TapDestination>[];
    planId = (await (db.select(
      db.plans,
    )..where((p) => p.isDefault.equals(true))).getSingle()).id;
  });

  tearDown(() async {
    coordinatorSub.close();
    container.dispose();
    await db.close();
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
  });

  Future<void> settle() async {
    await pumpEventQueue(times: 50);
  }

  Future<void> boot({
    NotificationEvent? launchEvent,
    NotificationPermissionStatus? permission,
  }) async {
    gateway = FakeNotificationGateway(permission: permission ?? _granted);
    if (launchEvent != null) gateway.setLaunchEvent(launchEvent);
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        notificationGatewayProvider.overrideWithValue(gateway),
        clockProvider.overrideWithValue(clock.call),
        notificationTapNavigationProvider.overrideWithValue(taps.add),
      ],
    );
    // Instantiate the coordinator and keep it alive, like `main` does.
    coordinatorSub = container.listen(
      timerNotificationCoordinatorProvider,
      (_, __) {},
      fireImmediately: true,
    );
    await settle();
  }

  TimerRepository repo() => container.read(timerRepositoryProvider);

  Future<void> waitFor(
    bool Function() condition, {
    String reason = 'condition not reached',
  }) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) fail(reason);
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<void> waitForActiveStatus(domain.SessionStatus? expected) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (true) {
      final active = await repo().watchActiveSession().first;
      if (active?.status == expected) return;
      if (DateTime.now().isAfter(deadline)) {
        fail('active status never became $expected');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  test('initializes once and drains stream-driven syncs', () async {
    await boot();

    expect(gateway.initializeCount, 1);
    // The initial sync plus the initial emissions of the setting/permission
    // streams all cancel when there is no active session.
    expect(gateway.cancelCount, greaterThanOrEqualTo(1));
    expect(gateway.showCount, 0);
  });

  test('an active-session change triggers a sync', () async {
    await boot();
    expect(gateway.showCount, 0);

    await repo().start(planId: planId);

    await waitFor(() => gateway.showCount == 1, reason: 'no RUNNING post');
    expect(gateway.shown.last, isA<ShowRunning>());
  });

  test('a setting-stream change triggers a sync', () async {
    await boot();
    await repo().start(planId: planId);
    await waitFor(() => gateway.showCount == 1);

    final cancelsBefore = gateway.cancelCount;
    await settings.setShowTimerNotification(false);

    await waitFor(
      () => gateway.cancelCount > cancelsBefore,
      reason: 'turning the setting off did not cancel',
    );
  });

  test('turning the setting back on posts the notification again', () async {
    await boot();
    await repo().start(planId: planId);
    await waitFor(() => gateway.showCount == 1);

    final cancelsBefore = gateway.cancelCount;
    await settings.setShowTimerNotification(false);
    await waitFor(
      () => gateway.cancelCount > cancelsBefore,
      reason: 'turning the setting off did not cancel',
    );

    final showsBefore = gateway.showCount;
    await settings.setShowTimerNotification(true);
    await waitFor(
      () => gateway.showCount > showsBefore,
      reason: 'turning the setting on did not post',
    );
  });

  test('resume refreshes permission and syncs', () async {
    await boot();
    final queriesBefore = gateway.getPermissionStatusCount;
    final syncsBefore = gateway.showCount + gateway.cancelCount;

    final binding = TestWidgetsFlutterBinding.instance;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    await waitFor(
      () =>
          gateway.getPermissionStatusCount > queriesBefore &&
          gateway.showCount + gateway.cancelCount > syncsBefore,
      reason: 'resume did not refresh permission and sync',
    );
  });

  test('action events pause, resume and stop the session', () async {
    await boot();
    await repo().start(planId: planId);
    await waitForActiveStatus(domain.SessionStatus.running);

    clock.now = utcMs(8, 5);
    gateway.emitEvent(const NotificationEvent(actionId: 'pause'));
    await waitForActiveStatus(domain.SessionStatus.paused);

    clock.now = utcMs(8, 10);
    gateway.emitEvent(const NotificationEvent(actionId: 'resume'));
    await waitForActiveStatus(domain.SessionStatus.running);

    clock.now = utcMs(8, 15);
    gateway.emitEvent(const NotificationEvent(actionId: 'stop'));
    await waitForActiveStatus(null);
  });

  test('unknown and empty action ids do nothing', () async {
    await boot();
    await repo().start(planId: planId);
    await waitFor(() => gateway.showCount == 1);
    await settle();

    final operationsBefore = gateway.showCount + gateway.cancelCount;
    gateway.emitEvent(const NotificationEvent(actionId: 'bogus'));
    gateway.emitEvent(
      const NotificationEvent(actionId: '', payload: 'open_timer'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(gateway.showCount + gateway.cancelCount, operationsBefore);
    expect(taps, isEmpty);
  });

  test(
    'a tap opens Focus with an active session and Today without one',
    () async {
      await boot();
      await repo().start(planId: planId);
      await waitForActiveStatus(domain.SessionStatus.running);

      taps.clear();
      gateway.emitEvent(const NotificationEvent(payload: 'open_timer'));
      await waitFor(() => taps.isNotEmpty, reason: 'tap did not navigate');
      expect(taps.last, TapDestination.focus);

      clock.now = utcMs(8, 10);
      await repo().stop(stopAt: clock.now);
      await waitForActiveStatus(null);

      taps.clear();
      gateway.emitEvent(const NotificationEvent(payload: 'open_timer'));
      await waitFor(() => taps.isNotEmpty, reason: 'tap did not navigate');
      expect(taps.last, TapDestination.today);
    },
  );

  test(
    'restoreDefaults brings the timer notification back for a RUNNING session',
    () async {
      await boot();
      await repo().start(planId: planId);
      await waitFor(() => gateway.showCount == 1);
      expect(gateway.shown.last, isA<ShowRunning>());

      final int cancelsBefore = gateway.cancelCount;
      await settings.setShowTimerNotification(false);
      await waitFor(
        () => gateway.cancelCount > cancelsBefore,
        reason: 'turning the setting off did not cancel',
      );
      final int showsWhileOff = gateway.showCount;

      await settings.restoreDefaults();
      await waitFor(
        () => gateway.showCount > showsWhileOff,
        reason: 'restore defaults did not re-post the RUNNING notification',
      );
      expect(gateway.shown.last, isA<ShowRunning>());
    },
  );

  test('restoreDefaults keeps the stored value and posts nothing when permission is denied', () async {
    await boot(
      permission: const NotificationPermissionStatus(
        granted: false,
        runtimePermissionApplies: true,
      ),
    );
    await repo().start(planId: planId);
    await settle();
    final int showsWhileDenied = gateway.showCount;

    await settings.setShowTimerNotification(false);
    await settings.restoreDefaults();
    await settle();

    expect(gateway.showCount, showsWhileDenied);
    expect(gateway.shown, isEmpty);
    expect((await settings.read()).showTimerNotification, isTrue);
  });
  test('the launch event is handled exactly once', () async {
    await boot(launchEvent: const NotificationEvent(payload: 'open_timer'));

    expect(gateway.getLaunchEventCount, 1);
    expect(taps, <TapDestination>[TapDestination.today]);
    await settle();
    expect(taps.length, 1);
  });
}
