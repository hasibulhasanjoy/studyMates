import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/features/timer/data/timer_notification_actions.dart';
import 'package:studymates/features/timer/data/timer_notification_service.dart';
import 'package:studymates/features/timer/domain/session.dart' as domain;
import 'package:studymates/features/timer/domain/timer_notification_action.dart';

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
  group('TimerNotificationActions', () {
    late AppDatabase db;
    late SettingsRepositoryImpl settings;
    late FakeClock clock;
    late String planId;
    late FakeNotificationGateway gateway;
    late TimerNotificationService service;
    late TimerNotificationActions actions;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.customStatement('PRAGMA foreign_keys = ON');
      settings = SettingsRepositoryImpl(db);
      clock = FakeClock(utcMs(8, 0));
      planId = await generalPlanId(db);
      await seedSubject(db, id: 'sub-1', planId: planId, name: 'English');
      gateway = FakeNotificationGateway();
      service = TimerNotificationService(gateway: gateway, now: clock.call);
      actions = TimerNotificationActions(service: service, now: clock.call);
    });

    tearDown(() async {
      await db.close();
    });

    test('pause transitions running → paused and re-syncs', () async {
      final repo = DriftTimerRepository(db, settings, clock.call);
      await repo.start(planId: planId, subjectId: 'sub-1');
      clock.now = utcMs(8, 5);
      final before = gateway.showCount + gateway.cancelCount;

      await actions.pause(db);

      final active = await repo.watchActiveSession().first;
      expect(active?.status, domain.SessionStatus.paused);
      expect(gateway.showCount + gateway.cancelCount, before + 1);
    });

    test('resume transitions paused → running and re-syncs', () async {
      final repo = DriftTimerRepository(db, settings, clock.call);
      await repo.start(planId: planId, subjectId: 'sub-1');
      clock.now = utcMs(8, 5);
      await repo.pause();
      final before = gateway.showCount + gateway.cancelCount;

      await actions.resume(db);

      final active = await repo.watchActiveSession().first;
      expect(active?.status, domain.SessionStatus.running);
      expect(gateway.showCount + gateway.cancelCount, before + 1);
    });

    test('stop completes the session and re-syncs', () async {
      final repo = DriftTimerRepository(db, settings, clock.call);
      await repo.start(planId: planId, subjectId: 'sub-1');
      clock.now = utcMs(8, 5);
      final before = gateway.showCount + gateway.cancelCount;

      await actions.stop(db);

      final active = await repo.watchActiveSession().first;
      expect(active, isNull);
      expect(gateway.showCount + gateway.cancelCount, before + 1);
    });

    test('stop with no active session is a no-op', () async {
      final before = gateway.showCount + gateway.cancelCount;
      await actions.stop(db);
      expect(gateway.showCount + gateway.cancelCount, before);
    });

    test('dispatch routes pause/resume/stop', () async {
      final repo = DriftTimerRepository(db, settings, clock.call);
      await repo.start(planId: planId, subjectId: 'sub-1');

      clock.now = utcMs(8, 5);
      expect(await actions.dispatch(TimerNotificationAction.pause, db), isTrue);
      clock.now = utcMs(8, 10);
      expect(
        await actions.dispatch(TimerNotificationAction.resume, db),
        isTrue,
      );
      clock.now = utcMs(8, 15);
      expect(await actions.dispatch(TimerNotificationAction.stop, db), isTrue);
      expect(gateway.showCount + gateway.cancelCount, 3);
    });

    test('dispatch with null returns false', () async {
      expect(await actions.dispatch(null, db), isFalse);
      expect(gateway.showCount + gateway.cancelCount, 0);
    });
  });
}
