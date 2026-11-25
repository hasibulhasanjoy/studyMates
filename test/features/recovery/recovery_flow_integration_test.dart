@Timeout(Duration(seconds: 30))
library;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/recovery/domain/recovery_repository.dart';
import 'package:studymates/features/recovery/domain/recovery_rules.dart';
import 'package:studymates/features/recovery/presentation/providers/pending_session_providers.dart';
import 'package:studymates/features/recovery/presentation/providers/recovery_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';
import 'package:studymates/features/timer/presentation/providers/timer_notification_coordinator.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../helpers/fake_clock.dart';
import '../../support/tz_zone_rules.dart';
import '../../utils/fake_notification_gateway.dart';

int at(int day, int hour, [int minute = 0, int second = 0]) {
  return DateTime.utc(
    2026,
    11,
    day,
    hour,
    minute,
    second,
  ).millisecondsSinceEpoch;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(tzdata.initializeTimeZones);

  late AppDatabase db;
  late FakeClock clock;
  late FakeNotificationGateway gateway;
  late ProviderContainer container;
  late RecoveryRepository recovery;
  late TimerRepository timer;
  ProviderSubscription<void>? coordinator;
  ProviderSubscription<PendingSessionInfo?>? pending;
  late String planId;

  Future<void> waitFor(
    bool Function() condition, {
    String message = 'condition',
  }) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) fail('timed out waiting: $message');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  Future<void> boot({int startHour = 20}) async {
    db = AppDatabase(NativeDatabase.memory());
    clock = FakeClock(at(10, startHour));
    gateway = FakeNotificationGateway();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        notificationGatewayProvider.overrideWithValue(gateway),
        clockProvider.overrideWithValue(clock.call),
        zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
        notificationTapNavigationProvider.overrideWithValue((_) {}),
      ],
    );
    addTearDown(() async {
      pending?.close();
      coordinator?.close();
      container.dispose();
      await db.close();
    });

    final PlanRow plan = await (db.select(
      db.plans,
    )..where((row) => row.isDefault.equals(true))).getSingle();
    planId = plan.id;
    recovery = container.read(recoveryRepositoryProvider);
    timer = container.read(timerRepositoryProvider);
  }

  Future<Session> startRunning() => timer.start(planId: planId);

  Future<void> armPending() async {
    pending = container.listen(
      pendingSessionProvider,
      (_, __) {},
      fireImmediately: true,
    );
  }

  Future<void> armNotification() async {
    coordinator = container.listen(
      timerNotificationCoordinatorProvider,
      (_, __) {},
      fireImmediately: true,
    );
    await waitFor(() => gateway.initializeCount == 1, message: 'initialize');
  }

  test(
    'recovering a forgotten RUNNING session cancels the notification',
    () async {
      await boot();
      final Session session = await startRunning();
      await armPending();
      await armNotification();
      clock.now = at(11, 7);
      await waitFor(
        () => container.read(pendingSessionProvider)?.sessionId == session.id,
        message: 'pending banner',
      );
      await waitFor(
        () => gateway.showCount >= 1,
        message: 'notification shown',
      );

      final int cancelledBefore = gateway.cancelCount;
      final RecoveryOutcome outcome = await recovery.recover(
        session.id,
        at(10, 22, 30),
      );

      expect(
        outcome.durationMs,
        const Duration(hours: 2, minutes: 30).inMilliseconds,
      );
      expect(outcome.endedAt, at(10, 22, 30));
      expect(outcome.studyDay, const DateOnly(2026, 11, 10));

      await waitFor(
        () => gateway.cancelCount > cancelledBefore,
        message: 'notification cancelled',
      );
      await waitFor(
        () => container.read(pendingSessionProvider) == null,
        message: 'pending cleared',
      );

      final SessionRow row = await db.select(db.sessions).getSingle();
      expect(row.status.storedValue, 'COMPLETED');
      expect(row.endedAt, at(10, 22, 30));
      final SegmentRow segment = await db
          .select(db.sessionSegments)
          .getSingle();
      expect(segment.endAt, at(10, 22, 30));
    },
  );

  test('a forgotten PAUSED session finishes at its exact pause time', () async {
    await boot();
    final Session session = await startRunning();
    clock.advance(const Duration(minutes: 40));
    await timer.pause();
    clock.now = at(11, 7);
    await armPending();
    await waitFor(
      () => container.read(pendingSessionProvider)?.sessionId == session.id,
      message: 'pending banner',
    );

    final RecoverySessionDetails details = (await recovery
        .watch(session.id)
        .first)!;
    final int defaultEnd = RecoveryRules.defaultEndAt(
      status: details.session.status,
      segments: details.session.segments,
      now: clock(),
    );
    expect(defaultEnd, at(10, 20, 40));

    final RecoveryOutcome outcome = await recovery.recover(
      session.id,
      defaultEnd,
    );
    expect(outcome.durationMs, const Duration(minutes: 40).inMilliseconds);
    expect(outcome.endedAt, at(10, 20, 40));

    final SessionRow row = await db.select(db.sessions).getSingle();
    expect(row.status.storedValue, 'COMPLETED');
    expect(row.endedAt, at(10, 20, 40));
  });

  test(
    'discarding a pending session cancels the notification and clears it',
    () async {
      await boot();
      final Session session = await startRunning();
      await armPending();
      await armNotification();
      clock.now = at(11, 7);
      await waitFor(
        () => container.read(pendingSessionProvider)?.sessionId == session.id,
        message: 'pending banner',
      );
      await waitFor(
        () => gateway.showCount >= 1,
        message: 'notification shown',
      );

      final int cancelledBefore = gateway.cancelCount;
      await recovery.discard(session.id);

      await waitFor(
        () => gateway.cancelCount > cancelledBefore,
        message: 'notification cancelled',
      );
      await waitFor(
        () => container.read(pendingSessionProvider) == null,
        message: 'pending cleared',
      );
      expect(await db.select(db.sessions).get(), isEmpty);
      expect(await db.select(db.sessionSegments).get(), isEmpty);
    },
  );
}
