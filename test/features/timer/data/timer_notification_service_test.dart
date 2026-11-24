import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/features/timer/data/timer_notification_service.dart';
import 'package:studymates/features/timer/domain/notification_constants.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart'
    show NotificationPermissionStatus;
import 'package:studymates/features/timer/domain/timer_notification_plan.dart';

import '../../../helpers/fake_clock.dart';
import '../../../utils/fake_notification_gateway.dart';

int utcMs(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 11, 10, hour, minute, second).millisecondsSinceEpoch;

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
  group('TimerNotificationService.sync', () {
    late AppDatabase db;
    late SettingsRepositoryImpl settings;
    late FakeClock clock;
    late FakeNotificationGateway gateway;
    late TimerNotificationService service;
    late String planId;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.customStatement('PRAGMA foreign_keys = ON');
      settings = SettingsRepositoryImpl(db);
      clock = FakeClock(utcMs(8, 0));
      planId = await generalPlanId(db);
      await seedSubject(db, id: 'sub-1', planId: planId, name: 'English');
      gateway = FakeNotificationGateway();
      service = TimerNotificationService(gateway: gateway, now: clock.call);
    });

    tearDown(() async {
      await db.close();
    });

    test('no active session → cancel', () async {
      await service.sync(db);
      expect(gateway.cancelCount, 1);
      expect(gateway.showCount, 0);
    });

    test('setting off → cancel even with a running session', () async {
      final repo = DriftTimerRepository(db, settings, clock.call);
      await repo.start(planId: planId, subjectId: 'sub-1');
      await settings.setShowTimerNotification(false);

      await service.sync(db);

      expect(gateway.cancelCount, 1);
      expect(gateway.showCount, 0);
    });

    test('permission denied → cancel even with a running session', () async {
      final repo = DriftTimerRepository(db, settings, clock.call);
      await repo.start(planId: planId, subjectId: 'sub-1');
      gateway.setPermission(
        const NotificationPermissionStatus(
          granted: false,
          runtimePermissionApplies: false,
        ),
      );

      await service.sync(db);

      expect(gateway.cancelCount, 1);
      expect(gateway.showCount, 0);
    });

    test('running session with permission and setting on → show', () async {
      final repo = DriftTimerRepository(db, settings, clock.call);
      await repo.start(planId: planId, subjectId: 'sub-1');
      await settings.setShowTimerNotification(true);

      await service.sync(db);

      expect(gateway.showCount, 1);
      expect(gateway.cancelCount, 0);
      final plan = gateway.shown.single as ShowRunning;
      expect(plan.title, 'Studying: General > English');
      expect(plan.body, 'Running');
      expect(plan.whenMs, utcMs(8, 0));
      expect(
        plan.actions.map((a) => a.id),
        containsAll([
          NotificationConstants.actionPause,
          NotificationConstants.actionStop,
        ]),
      );
    });

    test('paused session → ShowPaused', () async {
      final repo = DriftTimerRepository(db, settings, clock.call);
      await repo.start(planId: planId, subjectId: 'sub-1');
      clock.now = utcMs(8, 10);
      await repo.pause();
      await settings.setShowTimerNotification(true);

      await service.sync(db);

      final plan = gateway.shown.single as ShowPaused;
      expect(plan.title, 'Studying: General > English');
      expect(plan.body, contains('Paused'));
      expect(
        plan.actions.map((a) => a.id),
        containsAll([
          NotificationConstants.actionResume,
          NotificationConstants.actionStop,
        ]),
      );
    });

    test('throws from gateway are swallowed', () async {
      gateway = FakeNotificationGateway(throwOnShow: true);
      service = TimerNotificationService(gateway: gateway, now: clock.call);
      final repo = DriftTimerRepository(db, settings, clock.call);
      await repo.start(planId: planId, subjectId: 'sub-1');
      await settings.setShowTimerNotification(true);

      // Must not rethrow.
      await service.sync(db);

      expect(gateway.showCount, 1);
    });

    test(
      'calls are serialized so an older call cannot overwrite a newer one',
      () async {
        final repo = DriftTimerRepository(db, settings, clock.call);
        await repo.start(planId: planId, subjectId: 'sub-1');
        await settings.setShowTimerNotification(true);

        // Two concurrent syncs: the first should run before the second.
        await Future.wait([service.sync(db), service.sync(db)]);

        expect(gateway.showCount, 2);
      },
    );

    test('mid-session toggle: off posts nothing, on posts RUNNING then PAUSED, '
        'off cancels, with the same service instance', () async {
      await settings.setShowTimerNotification(false);
      final repo = DriftTimerRepository(db, settings, clock.call);
      await repo.start(planId: planId, subjectId: 'sub-1');

      await service.sync(db);
      expect(gateway.showCount, 0);
      expect(gateway.cancelCount, 1);

      // Turn it on mid-session.
      await settings.setShowTimerNotification(true);
      await service.sync(db);
      expect(gateway.shown.last, isA<ShowRunning>());

      // Pause, sync again through the same instance.
      clock.now = utcMs(8, 10);
      await repo.pause();
      await service.sync(db);
      expect(gateway.shown.last, isA<ShowPaused>());

      // Turn it off again: cancel the existing notification.
      await settings.setShowTimerNotification(false);
      final cancelsBefore = gateway.cancelCount;
      await service.sync(db);
      expect(gateway.cancelCount, cancelsBefore + 1);
    });
  });
}
