@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/features/recovery/presentation/pending_banner_text.dart';
import 'package:studymates/features/recovery/presentation/providers/pending_session_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../helpers/fake_clock.dart';
import '../../support/tz_zone_rules.dart';

int at(int hour) => DateTime.utc(2026, 11, 12, hour, 0).millisecondsSinceEpoch;

Future<void> settle() async {
  await pumpEventQueue(times: 20);
  await Future<void>.delayed(const Duration(milliseconds: 10));
  await pumpEventQueue(times: 20);
}

Future<String> defaultPlanId(AppDatabase db) async {
  final PlanRow row =
      await (db.select(db.plans)..where((Plans p) => p.isDefault.equals(true)))
          .getSingle();
  return row.id;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeClock clock;
  late ProviderContainer container;
  late StreamController<int> ticks;

  setUpAll(tzdata.initializeTimeZones);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.doWhenOpened((_) async {});

    clock = FakeClock(at(8));
    ticks = StreamController<int>.broadcast();
    addTearDown(ticks.close);

    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock.call),
        zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
        pendingTickProvider.overrideWith((Ref ref) => ticks.stream),
      ],
    );
    addTearDown(container.dispose);

    container.listen(pendingSessionProvider, (_, __) {});
    // Prime the settings stream so threshold changes are observed later.
    container.read(appSettingsProvider);
  });

  test('real repositories drive the pending banner through its whole life', () async {
    final repo = container.read(timerRepositoryProvider);
    final settings = container.read(settingsRepositoryProvider);
    final planId = await defaultPlanId(db);

    final Session session = await repo.start(planId: planId);
    await settle();
    expect(session.startedAt, at(8));
    expect(container.read(pendingSessionProvider), isNull);

    // T+1h: still below the default 8-hour threshold.
    clock.advance(const Duration(hours: 1));
    ticks.add(clock.now);
    await settle();
    expect(container.read(pendingSessionProvider), isNull);

    // T+9h: crosses the threshold and the banner names the start time.
    clock.advance(const Duration(hours: 8));
    ticks.add(clock.now);
    await settle();
    final PendingSessionInfo? pending = container.read(pendingSessionProvider);
    expect(pending, isNotNull);
    expect(pending!.sessionId, session.id);
    expect(pending.startedAtMs, at(8));
    expect(
      pendingBannerTitle(pending.startedAtMs, TzZoneRules(tz.UTC)),
      'Unfinished session from Thu 12 Nov, 8:00 AM',
    );

    // Raising the threshold to 12 hides it; lowering it to 8 shows it again.
    await settings.setUnfinishedThresholdHours(12);
    await settle();
    expect(container.read(pendingSessionProvider), isNull);

    await settings.setUnfinishedThresholdHours(8);
    await settle();
    expect(container.read(pendingSessionProvider), isNotNull);

    // Pause at T+9h resets the reference to the last segment end.
    await repo.pause();
    await settle();
    expect(container.read(pendingSessionProvider), isNull);

    // T+16h is 7h after the pause: not yet pending.
    clock.advance(const Duration(hours: 7));
    ticks.add(clock.now);
    await settle();
    expect(container.read(pendingSessionProvider), isNull);

    // T+18h is 9h after the pause: pending again, with the original start.
    clock.advance(const Duration(hours: 2));
    ticks.add(clock.now);
    await settle();
    final PendingSessionInfo? pausedPending = container.read(
      pendingSessionProvider,
    );
    expect(pausedPending, isNotNull);
    expect(pausedPending!.startedAtMs, at(8));

    await repo.stop(stopAtMs: clock.now);
    await settle();
    expect(container.read(pendingSessionProvider), isNull);
  });
}
