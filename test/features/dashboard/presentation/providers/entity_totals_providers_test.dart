@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/entity_totals.dart';
import 'package:studymates/features/dashboard/domain/plan_sparkline.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/features/dashboard/domain/stats_repository.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/dashboard/presentation/entity_total_display.dart';
import 'package:studymates/features/dashboard/presentation/providers/entity_totals_providers.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../../support/session_seed.dart';
import '../../../../support/tz_zone_rules.dart';

late TzZoneRules dhaka;

int dhakaAt(int y, int mo, int d, int h, int mi) =>
    dhaka.fromWallClock(DateOnly(y, mo, d), h * 60 + mi);

int mins(int value) => Duration(minutes: value).inMilliseconds;

/// Waits until [provider] holds a value matching [test].
Future<T> awaitAsyncValue<T>(
  ProviderContainer container,
  Provider<AsyncValue<T>> provider,
  bool Function(T value) test,
) {
  final Completer<T> completer = Completer<T>();
  final ProviderSubscription<AsyncValue<T>> subscription = container
      .listen<AsyncValue<T>>(provider, (_, AsyncValue<T> next) {
    final T? value = next.value;
    if (!completer.isCompleted && value != null && test(value)) {
      completer.complete(value);
    }
  }, fireImmediately: true);
  return completer.future
      .timeout(const Duration(seconds: 5))
      .whenComplete(subscription.close);
}

/// Waits until the stream [provider] holds a value matching [test].
Future<T> awaitStreamValue<T>(
  ProviderContainer container,
  StreamProvider<T> provider,
  bool Function(T value) test,
) {
  final Completer<T> completer = Completer<T>();
  final ProviderSubscription<AsyncValue<T>> subscription = container
      .listen<AsyncValue<T>>(provider, (_, AsyncValue<T> next) {
    final T? value = next.value;
    if (!completer.isCompleted && value != null && test(value)) {
      completer.complete(value);
    }
  }, fireImmediately: true);
  return completer.future
      .timeout(const Duration(seconds: 5))
      .whenComplete(subscription.close);
}

Future<int> awaitMs(
  ProviderContainer container,
  Provider<AsyncValue<int>> provider,
) {
  return awaitAsyncValue<int>(container, provider, (int value) => true);
}

Future<EntityTotals> awaitTotals(
  ProviderContainer container,
  bool Function(EntityTotals totals) test,
) {
  return awaitAsyncValue<EntityTotals>(container, entityTotalsProvider, test);
}

final class _FailingStatsRepository implements StatsRepository {
  @override
  Stream<List<StatsSession>> watchCompletedSessions(
    StatsRangeWindow window, {
    SessionCriteria criteria = SessionCriteria.none,
  }) {
    return Stream<List<StatsSession>>.error(StateError('stats unavailable'));
  }

  @override
  Stream<List<StatsSession>> watchAllCompleted() {
    return Stream<List<StatsSession>>.error(StateError('stats unavailable'));
  }

  @override
  Stream<List<StatsSession>> watchRecentCompletedForSubject(
    String subjectId, {
    int limit = 10,
  }) {
    return Stream<List<StatsSession>>.error(StateError('stats unavailable'));
  }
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

  ProviderContainer newContainer({
    int? clockMs,
    int dayStart = 0,
    StatsRepository? repository,
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        zoneRulesProvider.overrideWithValue(dhaka),
        dayStartMinutesProvider.overrideWithValue(dayStart),
        clockProvider.overrideWithValue(
          () => clockMs ?? dhakaAt(2026, 11, 9, 12, 0),
        ),
        if (repository != null)
          statsRepositoryProvider.overrideWith((ref) => repository),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('plan and subject totals match hand-calculated COMPLETED time', () async {
    final ProviderContainer container = newContainer();
    await seedPlan(db, id: 'p1');
    await seedPlan(db, id: 'p2', name: 'IELTS', color: 0xFFF2705E);
    await seedSubject(db, id: 's1', planId: 'p1');
    await seedSubject(db, id: 's2', planId: 'p2', name: 'Math');
    await seedSession(
      db,
      id: 'a',
      planId: 'p1',
      subjectId: 's1',
      startedAt: dhakaAt(2026, 11, 1, 8, 0),
      endedAt: dhakaAt(2026, 11, 1, 9, 30),
      segments: [(dhakaAt(2026, 11, 1, 8, 0), dhakaAt(2026, 11, 1, 9, 30))],
    );
    await seedSession(
      db,
      id: 'b',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 2, 8, 0),
      endedAt: dhakaAt(2026, 11, 2, 8, 30),
      segments: [(dhakaAt(2026, 11, 2, 8, 0), dhakaAt(2026, 11, 2, 8, 30))],
    );
    await seedSession(
      db,
      id: 'c',
      planId: 'p2',
      subjectId: 's2',
      startedAt: dhakaAt(2026, 11, 3, 8, 0),
      endedAt: dhakaAt(2026, 11, 3, 8, 45),
      segments: [(dhakaAt(2026, 11, 3, 8, 0), dhakaAt(2026, 11, 3, 8, 45))],
    );
    await seedSession(
      db,
      id: 'active',
      planId: 'p1',
      subjectId: 's1',
      startedAt: dhakaAt(2026, 11, 4, 8, 0),
      status: dbconv.SessionStatus.running,
      segments: [(dhakaAt(2026, 11, 4, 8, 0), null)],
    );

    final EntityTotals totals = await awaitTotals(
      container,
      (EntityTotals t) => t.allTimeMs == mins(165),
    );

    expect(totals.planTotal('p1'), mins(120));
    expect(totals.planTotal('p2'), mins(45));
    expect(await awaitMs(container, planTotalMsProvider('p1')), mins(120));
    expect(await awaitMs(container, subjectTotalMsProvider('s1')), mins(90));
    expect(await awaitMs(container, planNoSubjectTotalMsProvider('p1')), mins(30));
    expect(await awaitMs(container, planTotalMsProvider('unknown')), 0);
    expect(await awaitMs(container, subjectTotalMsProvider('unknown')), 0);
  });

  test('an archived plan keeps its total', () async {
    final ProviderContainer container = newContainer();
    await seedPlan(db, id: 'p1');
    await seedSession(
      db,
      id: 'a',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 1, 8, 0),
      endedAt: dhakaAt(2026, 11, 1, 9, 0),
      segments: [(dhakaAt(2026, 11, 1, 8, 0), dhakaAt(2026, 11, 1, 9, 0))],
    );
    await (db.update(db.plans)..where((Plans p) => p.id.equals('p1')))
        .write(const PlansCompanion(isArchived: Value<bool>(true)));

    expect(await awaitMs(container, planTotalMsProvider('p1')), mins(60));
  });

  test('totals re-emit after an insert and after a delete', () async {
    final ProviderContainer container = newContainer();
    await seedPlan(db, id: 'p1');
    await seedSession(
      db,
      id: 'keep',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 1, 8, 0),
      endedAt: dhakaAt(2026, 11, 1, 9, 0),
      segments: [(dhakaAt(2026, 11, 1, 8, 0), dhakaAt(2026, 11, 1, 9, 0))],
    );
    expect(
      await awaitTotals(container, (EntityTotals t) => t.allTimeMs == mins(60)),
      isNotNull,
    );

    await seedSession(
      db,
      id: 'added',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 2, 8, 0),
      endedAt: dhakaAt(2026, 11, 2, 8, 30),
      segments: [(dhakaAt(2026, 11, 2, 8, 0), dhakaAt(2026, 11, 2, 8, 30))],
    );
    final EntityTotals afterInsert = await awaitTotals(
      container,
      (EntityTotals t) => t.allTimeMs == mins(90),
    );
    expect(afterInsert.planTotal('p1'), mins(90));

    await (db.delete(db.sessions)..where((Sessions s) => s.id.equals('keep')))
        .go();
    final EntityTotals afterDelete = await awaitTotals(
      container,
      (EntityTotals t) => t.allTimeMs == mins(30),
    );
    expect(afterDelete.planTotal('p1'), mins(30));
  });

  test('sparkline buckets the last seven study days of one plan', () async {
    final ProviderContainer container = newContainer();
    await seedPlan(db, id: 'p1');
    await seedPlan(db, id: 'p2', name: 'IELTS');
    await seedSession(
      db,
      id: 'today',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 9, 8, 0),
      endedAt: dhakaAt(2026, 11, 9, 9, 0),
      segments: [(dhakaAt(2026, 11, 9, 8, 0), dhakaAt(2026, 11, 9, 9, 0))],
    );
    await seedSession(
      db,
      id: 'oldest',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 3, 8, 0),
      endedAt: dhakaAt(2026, 11, 3, 8, 30),
      segments: [(dhakaAt(2026, 11, 3, 8, 0), dhakaAt(2026, 11, 3, 8, 30))],
    );
    await seedSession(
      db,
      id: 'outside',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 2, 8, 0),
      endedAt: dhakaAt(2026, 11, 2, 8, 30),
      segments: [(dhakaAt(2026, 11, 2, 8, 0), dhakaAt(2026, 11, 2, 8, 30))],
    );
    await seedSession(
      db,
      id: 'other-plan',
      planId: 'p2',
      startedAt: dhakaAt(2026, 11, 9, 10, 0),
      endedAt: dhakaAt(2026, 11, 9, 11, 0),
      segments: [(dhakaAt(2026, 11, 9, 10, 0), dhakaAt(2026, 11, 9, 11, 0))],
    );

    final List<SparklinePoint> points = await awaitAsyncValue<List<SparklinePoint>>(
      container,
      planSparklineProvider('p1'),
      (List<SparklinePoint> value) => value.length == 7,
    );

    expect(points.last.studyDay, const DateOnly(2026, 11, 9));
    expect(points.last.durationMs, mins(60));
    expect(points.first.studyDay, const DateOnly(2026, 11, 3));
    expect(points.first.durationMs, mins(30));
    expect(sparklineTotalMs(points), mins(90));
  });

  test('a 04:00 day start re-buckets the sparkline window', () async {
    await seedPlan(db, id: 'p1');
    await seedSession(
      db,
      id: 'night',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 9, 2, 0),
      endedAt: dhakaAt(2026, 11, 9, 2, 30),
      segments: [(dhakaAt(2026, 11, 9, 2, 0), dhakaAt(2026, 11, 9, 2, 30))],
    );

    final List<SparklinePoint> midnight = await awaitAsyncValue<List<SparklinePoint>>(
      newContainer(),
      planSparklineProvider('p1'),
      (List<SparklinePoint> value) => value.length == 7,
    );
    final List<SparklinePoint> fourAm = await awaitAsyncValue<List<SparklinePoint>>(
      newContainer(dayStart: 4 * 60),
      planSparklineProvider('p1'),
      (List<SparklinePoint> value) => value.length == 7,
    );

    expect(midnight.last.studyDay, const DateOnly(2026, 11, 9));
    expect(midnight.last.durationMs, mins(30));
    expect(fourAm.last.studyDay, const DateOnly(2026, 11, 9));
    expect(fourAm.last.durationMs, 0);
    expect(fourAm[5].studyDay, const DateOnly(2026, 11, 8));
    expect(fourAm[5].durationMs, mins(30));
  });

  test('recent sessions are the newest 10 of one subject and stay live',
      () async {
    final ProviderContainer container = newContainer();
    await seedPlan(db, id: 'p1');
    await seedSubject(db, id: 's1', planId: 'p1');
    await seedSubject(db, id: 's2', planId: 'p1', name: 'Math');
    for (int i = 0; i < 12; i++) {
      await seedSession(
        db,
        id: 'r$i',
        planId: 'p1',
        subjectId: 's1',
        startedAt: dhakaAt(2026, 11, 1, 8, 0) + i * 3600000,
        endedAt: dhakaAt(2026, 11, 1, 8, 10) + i * 3600000,
        segments: [
          (dhakaAt(2026, 11, 1, 8, 0) + i * 3600000,
              dhakaAt(2026, 11, 1, 8, 10) + i * 3600000),
        ],
      );
    }
    await seedSession(
      db,
      id: 'other',
      planId: 'p1',
      subjectId: 's2',
      startedAt: dhakaAt(2026, 11, 1, 20, 0),
      endedAt: dhakaAt(2026, 11, 1, 20, 10),
      segments: [
        (dhakaAt(2026, 11, 1, 20, 0), dhakaAt(2026, 11, 1, 20, 10)),
      ],
    );

    final List<StatsSession> recent = await awaitStreamValue<List<StatsSession>>(
      container,
      subjectRecentSessionsProvider('s1'),
      (List<StatsSession> value) => value.length == 10,
    );
    expect(recent.first.id, 'r11');
    expect(recent.last.id, 'r2');

    await seedSession(
      db,
      id: 'newest',
      planId: 'p1',
      subjectId: 's1',
      startedAt: dhakaAt(2026, 11, 2, 8, 0),
      endedAt: dhakaAt(2026, 11, 2, 8, 10),
      segments: [
        (dhakaAt(2026, 11, 2, 8, 0), dhakaAt(2026, 11, 2, 8, 10)),
      ],
    );
    final List<StatsSession> updated = await awaitStreamValue<List<StatsSession>>(
      container,
      subjectRecentSessionsProvider('s1'),
      (List<StatsSession> value) => value.first.id == 'newest',
    );
    expect(updated, hasLength(10));
  });

  test('repository errors surface on the totals and the recent list', () async {
    final ProviderContainer container = newContainer(
      repository: _FailingStatsRepository(),
    );
    final ProviderSubscription<AsyncValue<EntityTotals>> totalsSub = container
        .listen(entityTotalsProvider, (_, __) {}, fireImmediately: true);
    addTearDown(totalsSub.close);
    final ProviderSubscription<AsyncValue<List<StatsSession>>> recentSub =
        container.listen(subjectRecentSessionsProvider('s1'), (_, __) {},
            fireImmediately: true);
    addTearDown(recentSub.close);
    await pumpEventQueue(times: 50);

    expect(container.read(entityTotalsProvider).hasError, isTrue);
    expect(container.read(subjectRecentSessionsProvider('s1')).hasError, isTrue);
    expect(
      formatTotalMs(container.read(planTotalMsProvider('p1'))),
      kUnknownTotal,
    );
  });

  test('formatTotalMs never fakes a zero while loading', () {
    expect(formatTotalMs(const AsyncLoading<int>()), kUnknownTotal);
    expect(
      formatTotalMs(AsyncError<int>(StateError('x'), StackTrace.empty)),
      kUnknownTotal,
    );
    expect(formatTotalMs(const AsyncData<int>(0)), '0m');
    expect(formatTotalMs(const AsyncData<int>(5400000)), '1h 30m');
  });
}