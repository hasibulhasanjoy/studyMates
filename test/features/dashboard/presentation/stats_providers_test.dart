import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../support/session_seed.dart';
import '../../../support/tz_zone_rules.dart';

late TzZoneRules dhaka;

int dhakaAt(int y, int mo, int d, int h, int mi) =>
    dhaka.fromWallClock(DateOnly(y, mo, d), h * 60 + mi);

int mins(int value) => Duration(minutes: value).inMilliseconds;

Future<StatsResult> awaitResultWhere(
  ProviderContainer container,
  StatsRequest request,
  bool Function(StatsResult result) test,
) {
  final Completer<StatsResult> completer = Completer<StatsResult>();
  final ProviderSubscription<AsyncValue<StatsResult>> subscription =
      container.listen<AsyncValue<StatsResult>>(
        statsResultProvider(request),
        (_, AsyncValue<StatsResult> next) {
          final StatsResult? value = next.value;
          if (!completer.isCompleted && value != null && test(value)) {
            completer.complete(value);
          }
        },
        fireImmediately: true,
      );
  return completer.future
      .timeout(const Duration(seconds: 10))
      .whenComplete(subscription.close);
}

void main() {
  late AppDatabase db;

  setUpAll(() {
    tzdata.initializeTimeZones();
    dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
  });

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.doWhenOpened((_) async {});
  });

  tearDown(() async {
    await db.close();
  });

  ProviderContainer newContainer() {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        zoneRulesProvider.overrideWithValue(dhaka),
      ],
    );
    addTearDown(container.dispose);
    // Keep the settings stream alive: a bare `.future` read on an autoDispose
    // provider is disposed while still loading.
    final settingsSubscription = container.listen(
      appSettingsProvider,
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(settingsSubscription.close);
    return container;
  }

  Future<void> seedDaySessions() async {
    await seedPlan(db, id: 'p1');
    await seedSession(
      db,
      id: 'a',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 9, 8, 0),
      endedAt: dhakaAt(2026, 11, 9, 9, 0),
      segments: [(dhakaAt(2026, 11, 9, 8, 0), dhakaAt(2026, 11, 9, 9, 0))],
    );
    await seedSession(
      db,
      id: 'b',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 9, 11, 0),
      endedAt: dhakaAt(2026, 11, 9, 11, 30),
      segments: [
        (dhakaAt(2026, 11, 9, 11, 0), dhakaAt(2026, 11, 9, 11, 30)),
      ],
    );
    await seedSession(
      db,
      id: 'running',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 9, 10, 0),
      status: dbconv.SessionStatus.running,
      segments: [(dhakaAt(2026, 11, 9, 10, 0), null)],
    );
  }

  group('StatsRequest', () {
    test('value equality and hashCode', () {
      const DateOnly day = DateOnly(2026, 11, 9);
      const StatsRequest a = StatsRequest(
        kind: StatsRangeKind.week,
        selectedDate: day,
      );
      const StatsRequest b = StatsRequest(
        kind: StatsRangeKind.week,
        selectedDate: day,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        a,
        isNot(
          const StatsRequest(kind: StatsRangeKind.day, selectedDate: day),
        ),
      );
      expect(
        a,
        isNot(
          const StatsRequest(
            kind: StatsRangeKind.week,
            selectedDate: DateOnly(2026, 11, 10),
          ),
        ),
      );
    });
  });

  group('statsResultProvider', () {
    test('a Day request totals COMPLETED sessions only', () async {
      await seedDaySessions();
      final ProviderContainer container = newContainer();
      await container.read(appSettingsProvider.future);
      const StatsRequest request = StatsRequest(
        kind: StatsRangeKind.day,
        selectedDate: DateOnly(2026, 11, 9),
      );

      final StatsResult result = await awaitResultWhere(
        container,
        request,
        (_) => true,
      );

      expect(result.totalMs, mins(90));
      expect(result.sessionCount, 2);
      expect(result.studiedDays, 1);
      expect(result.days, hasLength(1));
      expect(result.window, isNot(isNull));
      expect(
        result.window,
        StatsRangeResolver.resolve(
          kind: StatsRangeKind.day,
          selectedDate: const DateOnly(2026, 11, 9),
          dayStartMinutes: 0,
          zone: dhaka,
        ),
      );
    });

    test('an empty Day request is empty with a zero day', () async {
      await seedPlan(db, id: 'p1');
      final ProviderContainer container = newContainer();
      await container.read(appSettingsProvider.future);
      const StatsRequest request = StatsRequest(
        kind: StatsRangeKind.day,
        selectedDate: DateOnly(2026, 11, 7),
      );

      final StatsResult result = await awaitResultWhere(
        container,
        request,
        (_) => true,
      );

      expect(result.isEmpty, isTrue);
      expect(result.totalMs, 0);
      expect(result.days.single.totalMs, 0);
      expect(result.bestDay, isNull);
    });

    test('a Month request covers the whole calendar month', () async {
      final ProviderContainer container = newContainer();
      await container.read(appSettingsProvider.future);
      const StatsRequest request = StatsRequest(
        kind: StatsRangeKind.month,
        selectedDate: DateOnly(2026, 11, 15),
      );

      final StatsResult result = await awaitResultWhere(
        container,
        request,
        (_) => true,
      );

      expect(result.days, hasLength(30));
      expect(result.window.firstDay, const DateOnly(2026, 11, 1));
      expect(result.window.lastDay, const DateOnly(2026, 11, 30));
    });

    test('day-start 0 to 240 re-buckets a Week without losing time', () async {
      await seedPlan(db, id: 'p1');
      await seedSession(
        db,
        id: 'late',
        planId: 'p1',
        startedAt: dhakaAt(2026, 11, 12, 1, 30),
        endedAt: dhakaAt(2026, 11, 12, 2, 0),
        segments: [
          (dhakaAt(2026, 11, 12, 1, 30), dhakaAt(2026, 11, 12, 2, 0)),
        ],
      );
      final ProviderContainer container = newContainer();
      await container.read(appSettingsProvider.future);
      const StatsRequest request = StatsRequest(
        kind: StatsRangeKind.week,
        selectedDate: DateOnly(2026, 11, 12),
      );

      final StatsResult before = await awaitResultWhere(
        container,
        request,
        (_) => true,
      );
      expect(before.totalMs, mins(30));
      expect(before.days[6].date, const DateOnly(2026, 11, 12));
      expect(before.days[6].totalMs, mins(30));

      await container.read(settingsRepositoryProvider).setDayStartMinutes(4 * 60);
      final StatsRangeWindow expected = StatsRangeResolver.resolve(
        kind: StatsRangeKind.week,
        selectedDate: const DateOnly(2026, 11, 12),
        dayStartMinutes: 4 * 60,
        zone: dhaka,
      );
      final StatsResult after = await awaitResultWhere(
        container,
        request,
        (StatsResult r) => r.window == expected,
      );

      expect(after.totalMs, mins(30));
      expect(after.days[5].date, const DateOnly(2026, 11, 11));
      expect(after.days[5].totalMs, mins(30));
      expect(after.days[6].totalMs, 0);
    });

    test('equal requests resolve the same window', () async {
      final ProviderContainer container = newContainer();
      await container.read(appSettingsProvider.future);
      const StatsRequest a = StatsRequest(
        kind: StatsRangeKind.week,
        selectedDate: DateOnly(2026, 11, 12),
      );
      const StatsRequest b = StatsRequest(
        kind: StatsRangeKind.week,
        selectedDate: DateOnly(2026, 11, 12),
      );

      expect(
        container.read(statsWindowProvider(a)),
        container.read(statsWindowProvider(b)),
      );
    });
  });
}
