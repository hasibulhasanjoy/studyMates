@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/features/logs/data/drift_log_repository.dart';
import 'package:studymates/features/logs/domain/log_repository.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/logs/presentation/log_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../support/log_test_data.dart';
import '../../../support/test_timeouts.dart' as timeouts;
import '../../../support/tz_zone_rules.dart';

int utcMs(int month, int day, int hour, int minute) =>
    DateTime.utc(2026, month, day, hour, minute).millisecondsSinceEpoch;

LogSessionItem itemAt(String id, int startMs) => testCompletedItem(
  id: id,
  start: DateTime.fromMillisecondsSinceEpoch(startMs, isUtc: true),
  end: DateTime.fromMillisecondsSinceEpoch(
    startMs + const Duration(minutes: 30).inMilliseconds,
    isUtc: true,
  ),
);

/// A repository whose pages the test emits by hand, one controller per limit.
final class FakeLogRepository implements LogRepository {
  final List<int> limits = <int>[];
  final List<StreamController<LogPage>> _controllers =
      <StreamController<LogPage>>[];
  final List<Completer<void>> _subscriptionWaiters = <Completer<void>>[];

  @override
  Future<LogSessionItem?> getSession(String sessionId) async => null;

  @override
  Stream<LogPage> watchLogPage({
    required int limit,
    SessionCriteria criteria = SessionCriteria.none,
  }) {
    limits.add(limit);
    final StreamController<LogPage> controller = StreamController<LogPage>();
    _controllers.add(controller);
    for (final Completer<void> waiter in List<Completer<void>>.of(
      _subscriptionWaiters,
    )) {
      if (!waiter.isCompleted) waiter.complete();
    }
    _subscriptionWaiters.clear();
    return controller.stream;
  }

  /// Completes when the repository has been asked for [count] streams.
  Future<void> waitForSubscriptions(int count) {
    if (limits.length >= count) return Future<void>.value();
    final Completer<void> waiter = Completer<void>();
    _subscriptionWaiters.add(waiter);
    return timeouts.within(waiter.future);
  }

  /// Emits [page] on the newest stream.
  void emit(LogPage page) => _controllers.last.add(page);

  /// Closes every stream; call after the container is disposed.
  Future<void> dispose() async {
    for (final StreamController<LogPage> controller in _controllers) {
      await controller.close();
    }
  }
}

/// Mutable day-start setting used to prove regrouping without a new query.
final class TestDayStart extends Notifier<int> {
  @override
  int build() => 0;

  void set(int value) => state = value;
}

final NotifierProvider<TestDayStart, int> testDayStartProvider =
    NotifierProvider<TestDayStart, int>(TestDayStart.new);

void main() {
  late TzZoneRules utc;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  ProviderContainer containerWith(
    FakeLogRepository fake, {
    int? dayStartMinutes,
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        logRepositoryProvider.overrideWithValue(fake),
        zoneRulesProvider.overrideWithValue(utc),
        if (dayStartMinutes != null)
          dayStartMinutesProvider.overrideWithValue(dayStartMinutes)
        else
          dayStartMinutesProvider.overrideWith(
            (Ref ref) => ref.watch(testDayStartProvider),
          ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// Keeps the auto-dispose chain alive for the whole test.
  void keepAlive(ProviderContainer container) {
    final ProviderSubscription<AsyncValue<LogViewState>> subscription =
        container.listen(logViewProvider, (_, _) {});
    addTearDown(subscription.close);
  }

  group('T-19 Log providers', () {
    test('buildLogRepository returns the Drift implementation', () {
      final AppDatabase db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      expect(buildLogRepository(db), isA<DriftLogRepository>());
    });

    test('the first page asks for 50 rows and reports no more', () async {
      final FakeLogRepository fake = FakeLogRepository();
      addTearDown(fake.dispose);
      final ProviderContainer container = containerWith(
        fake,
        dayStartMinutes: 240,
      );
      keepAlive(container);

      expect(fake.limits, [kLogPageSize]);
      expect(container.read(logLimitProvider), kLogPageSize);
      expect(container.read(logViewProvider).hasValue, isFalse);

      final Future<LogPage> future = timeouts.within(
        container.read(logPageProvider.future),
      );
      fake.emit(
        LogPage(items: [itemAt('s1', utcMs(11, 10, 8, 0))], hasMore: false),
      );

      final LogPage page = await future;
      expect(page.items, hasLength(1));
      expect(container.read(logLimitProvider.notifier).pendingLimit, isNull);

      final LogViewState view = container.read(logViewProvider).value!;
      expect(view.groups.single.items.single.id, 's1');
      expect(view.hasMore, isFalse);
      expect(view.needsMoreToFill, isFalse);
    });

    test(
      'loadMore requests one more page and ignores repeats while pending',
      () async {
        final FakeLogRepository fake = FakeLogRepository();
        addTearDown(fake.dispose);
        final ProviderContainer container = containerWith(
          fake,
          dayStartMinutes: 240,
        );
        keepAlive(container);

        final Future<LogPage> first = timeouts.within(
          container.read(logPageProvider.future),
        );
        fake.emit(
          LogPage(items: [itemAt('s1', utcMs(11, 10, 8, 0))], hasMore: true),
        );
        await first;

        final LogLimitNotifier limits = container.read(
          logLimitProvider.notifier,
        );
        limits.loadMore();
        limits.loadMore();
        expect(container.read(logLimitProvider), 100);

        await fake.waitForSubscriptions(2);
        expect(fake.limits, [50, 100]);

        final Future<LogPage> second = timeouts.within(
          container.read(logPageProvider.future),
        );
        fake.emit(
          LogPage(
            items: [
              itemAt('s3', utcMs(11, 10, 10, 0)),
              itemAt('s2', utcMs(11, 10, 9, 0)),
              itemAt('s1', utcMs(11, 10, 8, 0)),
            ],
            hasMore: true,
          ),
        );
        await second;
        expect(limits.pendingLimit, isNull);

        limits.loadMore();
        expect(container.read(logLimitProvider), 150);
        await fake.waitForSubscriptions(3);
        expect(fake.limits, [50, 100, 150]);
      },
    );

    test('changing the day start regroups without a new query', () async {
      final FakeLogRepository fake = FakeLogRepository();
      addTearDown(fake.dispose);
      final ProviderContainer container = containerWith(fake);
      keepAlive(container);

      final Future<LogPage> future = timeouts.within(
        container.read(logPageProvider.future),
      );
      // 01:30 on 11 Nov: the new day with day start 00:00, the previous
      // study day with day start 04:00.
      fake.emit(
        LogPage(items: [itemAt('s1', utcMs(11, 11, 1, 30))], hasMore: false),
      );
      await future;
      expect(
        container.read(logViewProvider).value!.groups.single.studyDay,
        const DateOnly(2026, 11, 11),
      );

      container.read(testDayStartProvider.notifier).set(240);

      expect(
        container.read(logViewProvider).value!.groups.single.studyDay,
        const DateOnly(2026, 11, 10),
      );
      expect(fake.limits, [50]);
    });

    test(
      'needsMoreToFill only when a page has more rows but no group',
      () async {
        final FakeLogRepository fake = FakeLogRepository();
        addTearDown(fake.dispose);
        final ProviderContainer container = containerWith(
          fake,
          dayStartMinutes: 240,
        );
        keepAlive(container);

        final Future<LogPage> first = timeouts.within(
          container.read(logPageProvider.future),
        );
        fake.emit(
          LogPage(items: [itemAt('s1', utcMs(11, 10, 8, 0))], hasMore: true),
        );
        await first;

        final LogViewState view = container.read(logViewProvider).value!;
        expect(view.groups, isEmpty);
        expect(view.hasMore, isTrue);
        expect(view.needsMoreToFill, isTrue);

        container.read(logLimitProvider.notifier).loadMore();
        await fake.waitForSubscriptions(2);
        final Future<LogPage> second = timeouts.within(
          container.read(logPageProvider.future),
        );
        fake.emit(LogPage(items: const [], hasMore: false));
        await second;

        final LogViewState done = container.read(logViewProvider).value!;
        expect(done.groups, isEmpty);
        expect(done.hasMore, isFalse);
        expect(done.needsMoreToFill, isFalse);
      },
    );

    test('previous groups stay visible while a bigger page loads', () async {
      final FakeLogRepository fake = FakeLogRepository();
      addTearDown(fake.dispose);
      final ProviderContainer container = containerWith(
        fake,
        dayStartMinutes: 240,
      );
      keepAlive(container);

      final Future<LogPage> first = timeouts.within(
        container.read(logPageProvider.future),
      );
      fake.emit(
        LogPage(
          items: [
            itemAt('s3', utcMs(11, 12, 8, 0)),
            itemAt('s2', utcMs(11, 11, 8, 0)),
            itemAt('s1', utcMs(11, 10, 8, 0)),
          ],
          hasMore: true,
        ),
      );
      await first;
      expect(container.read(logViewProvider).value!.groups, hasLength(2));

      container.read(logLimitProvider.notifier).loadMore();
      await fake.waitForSubscriptions(2);

      final AsyncValue<LogPage> page = container.read(logPageProvider);
      expect(page.isLoading, isTrue);
      expect(page.hasValue, isTrue);
      final LogViewState view = container.read(logViewProvider).value!;
      expect(view.groups, hasLength(2));
      expect(view.groups.first.items.single.id, 's3');
    });

    test(
      'a real database groups a 01:30 session under the previous day',
      () async {
        final AppDatabase db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final PlanRow plan = await (db.select(
          db.plans,
        )..where((Plans p) => p.isDefault.equals(true))).getSingle();

        final int start = utcMs(11, 11, 1, 30);
        final int end = utcMs(11, 11, 2, 0);
        await db.transaction(() async {
          await db
              .into(db.sessions)
              .insert(
                SessionsCompanion.insert(
                  id: 'early',
                  planId: plan.id,
                  startedAt: start,
                  endedAt: Value<int?>(end),
                  status: dbconv.SessionStatus.completed,
                  source: dbconv.SessionSource.timer,
                  createdAt: start,
                  updatedAt: start,
                ),
              );
          await db
              .into(db.sessionSegments)
              .insert(
                SessionSegmentsCompanion.insert(
                  id: 'early-seg',
                  sessionId: 'early',
                  startAt: start,
                  endAt: Value<int?>(end),
                  createdAt: start,
                  updatedAt: start,
                ),
              );
        });

        final ProviderContainer container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            zoneRulesProvider.overrideWithValue(utc),
            dayStartMinutesProvider.overrideWithValue(240),
          ],
        );
        addTearDown(container.dispose);
        keepAlive(container);

        final LogPage page = await timeouts.within(
          container.read(logPageProvider.future),
        );
        expect(page.items.single.id, 'early');

        final LogViewState view = container.read(logViewProvider).value!;
        expect(view.groups.single.studyDay, const DateOnly(2026, 11, 10));
        expect(view.groups.single.total, const Duration(minutes: 30));
      },
    );
  });
}
