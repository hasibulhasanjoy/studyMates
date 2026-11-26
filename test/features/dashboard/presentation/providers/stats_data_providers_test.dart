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
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/features/dashboard/domain/stats_repository.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/dashboard/domain/stats_summary.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_providers.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_selection_provider.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../../support/session_seed.dart';
import '../../../../support/tz_zone_rules.dart';

late TzZoneRules dhaka;

int dhakaAt(int y, int mo, int d, int h, int mi) =>
    dhaka.fromWallClock(DateOnly(y, mo, d), h * 60 + mi);

int mins(int value) => Duration(minutes: value).inMilliseconds;

/// Waits until the shared Stats stream emits a result matching [test].
Future<StatsResult> awaitStats(
  ProviderContainer container,
  bool Function(StatsResult result) test,
) {
  final Completer<StatsResult> completer = Completer<StatsResult>();
  final ProviderSubscription<AsyncValue<StatsResult>> subscription = container
      .listen<AsyncValue<StatsResult>>(statsDataProvider, (
        _,
        AsyncValue<StatsResult> next,
      ) {
        final StatsResult? value = next.value;
        if (!completer.isCompleted && value != null && test(value)) {
          completer.complete(value);
        }
      }, fireImmediately: true);
  return completer.future
      .timeout(const Duration(seconds: 10))
      .whenComplete(subscription.close);
}

/// Waits until the view model is data matching [test].
Future<StatsViewModel> awaitViewModel(
  ProviderContainer container,
  bool Function(StatsViewModel viewModel) test,
) {
  final Completer<StatsViewModel> completer = Completer<StatsViewModel>();
  final ProviderSubscription<AsyncValue<StatsViewModel>> subscription =
      container.listen<AsyncValue<StatsViewModel>>(statsViewModelProvider, (
        _,
        AsyncValue<StatsViewModel> next,
      ) {
        final StatsViewModel? value = next.value;
        if (!completer.isCompleted && value != null && test(value)) {
          completer.complete(value);
        }
      }, fireImmediately: true);
  return completer.future
      .timeout(const Duration(seconds: 10))
      .whenComplete(subscription.close);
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

  ProviderContainer newContainer({int? clockMs, StatsRepository? repository}) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        zoneRulesProvider.overrideWithValue(dhaka),
        clockProvider.overrideWithValue(
          () => clockMs ?? dhakaAt(2026, 11, 9, 12, 0),
        ),
        if (repository != null)
          statsRepositoryProvider.overrideWith((ref) => repository),
      ],
    );
    addTearDown(container.dispose);
    // Keep the settings stream listened while it loads; a bare `.future` read
    // is disposed before the first event on this Riverpod version.
    final ProviderSubscription<AsyncValue<AppSettings>> settingsSub = container
        .listen(appSettingsProvider, (_, __) {}, fireImmediately: true);
    addTearDown(settingsSub.close);
    return container;
  }

  Future<ProviderContainer> readyContainer({
    int? clockMs,
    StatsRepository? repository,
  }) async {
    final ProviderContainer container = newContainer(
      clockMs: clockMs,
      repository: repository,
    );
    await container
        .read(appSettingsProvider.future)
        .timeout(const Duration(seconds: 5));
    return container;
  }

  test(
    'Day, Week and Month numbers are hand-calculated from the window',
    () async {
      await seedPlan(db, id: 'p1');
      // 9 Nov: 60 + 30 minutes.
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
        startedAt: dhakaAt(2026, 11, 9, 10, 0),
        endedAt: dhakaAt(2026, 11, 9, 10, 30),
        segments: [(dhakaAt(2026, 11, 9, 10, 0), dhakaAt(2026, 11, 9, 10, 30))],
      );
      // 8 Nov: 60 minutes.
      await seedSession(
        db,
        id: 'c',
        planId: 'p1',
        startedAt: dhakaAt(2026, 11, 8, 20, 0),
        endedAt: dhakaAt(2026, 11, 8, 21, 0),
        segments: [(dhakaAt(2026, 11, 8, 20, 0), dhakaAt(2026, 11, 8, 21, 0))],
      );
      // 31 Oct: outside November.
      await seedSession(
        db,
        id: 'd',
        planId: 'p1',
        startedAt: dhakaAt(2026, 10, 31, 10, 0),
        endedAt: dhakaAt(2026, 10, 31, 11, 0),
        segments: [
          (dhakaAt(2026, 10, 31, 10, 0), dhakaAt(2026, 10, 31, 11, 0)),
        ],
      );
      final ProviderContainer container = await readyContainer();

      final StatsResult day = await awaitStats(
        container,
        (StatsResult r) => r.window.kind == StatsRangeKind.day,
      );
      expect(day.totalMs, mins(90));
      expect(day.sessionCount, 2);
      expect(day.studiedDays, 1);
      expect(day.days.single.date, const DateOnly(2026, 11, 9));

      container
          .read(statsSelectionProvider.notifier)
          .setMode(StatsRangeKind.week);
      final StatsResult week = await awaitStats(
        container,
        (StatsResult r) =>
            r.window.kind == StatsRangeKind.week && r.totalMs == mins(150),
      );
      expect(week.sessionCount, 3);
      expect(week.studiedDays, 2);
      expect(week.averagePerStudiedDayMs, mins(75));
      expect(week.bestDay?.date, const DateOnly(2026, 11, 9));
      expect(week.bestDay?.totalMs, mins(90));
      expect(week.window.firstDay, const DateOnly(2026, 11, 3));

      container
          .read(statsSelectionProvider.notifier)
          .setMode(StatsRangeKind.month);
      final StatsResult month = await awaitStats(
        container,
        (StatsResult r) =>
            r.window.kind == StatsRangeKind.month &&
            r.window.firstDay == const DateOnly(2026, 11, 1),
      );
      expect(month.totalMs, mins(150));
      expect(month.sessionCount, 3);
      expect(month.days, hasLength(30));
    },
    timeout: const Timeout(Duration(seconds: 20)),
  );

  test(
    'insert, edit and delete each re-emit without a manual refresh',
    () async {
      await seedPlan(db, id: 'p1');
      final ProviderContainer container = await readyContainer();
      final StatsResult empty = await awaitStats(container, (_) => true);
      expect(empty.sessionCount, 0);

      await seedSession(
        db,
        id: 's1',
        planId: 'p1',
        startedAt: dhakaAt(2026, 11, 9, 8, 0),
        endedAt: dhakaAt(2026, 11, 9, 9, 0),
        segments: [(dhakaAt(2026, 11, 9, 8, 0), dhakaAt(2026, 11, 9, 9, 0))],
      );
      final StatsResult added = await awaitStats(
        container,
        (StatsResult r) => r.sessionCount == 1,
      );
      expect(added.totalMs, mins(60));

      final SessionEditRepository edits = container.read(
        sessionEditRepositoryProvider,
      );
      await edits.saveEditedSession(
        SessionEditInput(
          sessionId: 's1',
          planId: 'p1',
          subjectId: null,
          note: null,
          segments: [
            EditedSegment(
              startAt: dhakaAt(2026, 11, 9, 8, 0),
              endAt: dhakaAt(2026, 11, 9, 8, 30),
            ),
          ],
        ),
      );
      final StatsResult edited = await awaitStats(
        container,
        (StatsResult r) => r.totalMs == mins(30),
      );
      expect(edited.sessionCount, 1);

      await edits.deleteSession('s1');
      final StatsResult deleted = await awaitStats(
        container,
        (StatsResult r) => r.sessionCount == 0,
      );
      expect(deleted.totalMs, 0);
    },
    timeout: const Timeout(Duration(seconds: 20)),
  );

  test('active and paused sessions never enter the numbers', () async {
    await seedPlan(db, id: 'p1');
    final ProviderContainer container = await readyContainer();
    final ProviderSubscription<AsyncValue<StatsResult>> live = container.listen(
      statsDataProvider,
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(live.close);
    await awaitStats(container, (StatsResult r) => r.sessionCount == 0);

    await seedSession(
      db,
      id: 'running',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 9, 10, 0),
      status: dbconv.SessionStatus.running,
      segments: [(dhakaAt(2026, 11, 9, 10, 0), null)],
    );
    await seedSession(
      db,
      id: 'paused',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 9, 11, 0),
      endedAt: dhakaAt(2026, 11, 9, 11, 10),
      status: dbconv.SessionStatus.paused,
      segments: [(dhakaAt(2026, 11, 9, 11, 0), dhakaAt(2026, 11, 9, 11, 10))],
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));

    final StatsResult result = container.read(statsDataProvider).requireValue;
    expect(result.totalMs, 0);
    expect(result.sessionCount, 0);
    expect(result.plans, isEmpty);
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('changing day start re-buckets an early-morning session', () async {
    await seedPlan(db, id: 'p1');
    // 01:30 falls on 9 Nov once the day starts at 04:00.
    await seedSession(
      db,
      id: 'early',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 10, 1, 30),
      endedAt: dhakaAt(2026, 11, 10, 2, 0),
      segments: [(dhakaAt(2026, 11, 10, 1, 30), dhakaAt(2026, 11, 10, 2, 0))],
    );
    final ProviderContainer container = await readyContainer(
      clockMs: dhakaAt(2026, 11, 10, 12, 0),
    );
    final StatsResult before = await awaitStats(
      container,
      (StatsResult r) => r.totalMs == mins(30),
    );
    expect(before.days.single.date, const DateOnly(2026, 11, 10));

    await container.read(settingsRepositoryProvider).setDayStartMinutes(4 * 60);
    final StatsResult after = await awaitStats(
      container,
      (StatsResult r) => r.sessionCount == 0,
    );
    expect(after.totalMs, 0);
    expect(after.window.firstDay, const DateOnly(2026, 11, 10));

    container.read(statsSelectionProvider.notifier).previous();
    final StatsResult previousDay = await awaitStats(
      container,
      (StatsResult r) =>
          r.window.firstDay == const DateOnly(2026, 11, 9) &&
          r.totalMs == mins(30),
    );
    expect(previousDay.sessionCount, 1);
  }, timeout: const Timeout(Duration(seconds: 20)));

  test(
    'a session crossing midnight counts fully on its start study day',
    () async {
      await seedPlan(db, id: 'p1');
      await seedSession(
        db,
        id: 'late',
        planId: 'p1',
        startedAt: dhakaAt(2026, 11, 9, 23, 30),
        endedAt: dhakaAt(2026, 11, 10, 0, 30),
        segments: [
          (dhakaAt(2026, 11, 9, 23, 30), dhakaAt(2026, 11, 10, 0, 30)),
        ],
      );
      final ProviderContainer container = await readyContainer(
        clockMs: dhakaAt(2026, 11, 10, 12, 0),
      );

      final StatsResult today = await awaitStats(
        container,
        (StatsResult r) => r.window.firstDay == const DateOnly(2026, 11, 10),
      );
      expect(today.totalMs, 0);

      container.read(statsSelectionProvider.notifier).previous();
      final StatsResult startDay = await awaitStats(
        container,
        (StatsResult r) =>
            r.window.firstDay == const DateOnly(2026, 11, 9) &&
            r.totalMs == mins(60),
      );
      expect(startDay.sessionCount, 1);
    },
    timeout: const Timeout(Duration(seconds: 20)),
  );

  test('archived plans appear while unused plans do not', () async {
    await seedPlan(db, id: 'p1', name: 'Alpha');
    await seedPlan(db, id: 'p2', name: 'Beta');
    await seedPlan(db, id: 'p3', name: 'Unused');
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
      planId: 'p2',
      startedAt: dhakaAt(2026, 11, 9, 10, 0),
      endedAt: dhakaAt(2026, 11, 9, 10, 30),
      segments: [(dhakaAt(2026, 11, 9, 10, 0), dhakaAt(2026, 11, 9, 10, 30))],
    );
    final ProviderContainer container = await readyContainer();
    await container
        .read(planRepositoryProvider)
        .setPlanArchived('p2', archived: true);

    final StatsResult result = await awaitStats(
      container,
      (StatsResult r) => r.plans.length == 2,
    );
    expect(result.plans.map((PlanTotal p) => p.planName), ['Alpha', 'Beta']);
    expect(result.plans.first.totalMs, mins(60));
    expect(result.plans.last.totalMs, mins(30));
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('view model maps label, arrows, summary and breakdown', () async {
    await seedPlan(db, id: 'p1');
    for (final (String id, int hour) in [('a', 8), ('b', 10)]) {
      await seedSession(
        db,
        id: id,
        planId: 'p1',
        startedAt: dhakaAt(2026, 11, 9, hour, 0),
        endedAt: dhakaAt(2026, 11, 9, hour + 1, 0),
        segments: [
          (dhakaAt(2026, 11, 9, hour, 0), dhakaAt(2026, 11, 9, hour + 1, 0)),
        ],
      );
    }
    await seedSession(
      db,
      id: 'c',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 8, 20, 0),
      endedAt: dhakaAt(2026, 11, 8, 21, 0),
      segments: [(dhakaAt(2026, 11, 8, 20, 0), dhakaAt(2026, 11, 8, 21, 0))],
    );
    final ProviderContainer container = await readyContainer();

    final StatsViewModel today = await awaitViewModel(
      container,
      (StatsViewModel vm) => !vm.isEmpty,
    );
    expect(today.label, 'Today');
    expect(today.selection.kind, StatsRangeKind.day);
    expect(today.canGoNext, isFalse);
    expect(today.isRefreshing, isFalse);
    expect(today.breakdown, hasLength(1));
    expect(today.breakdown.single.row.percentLabel, '100%');
    final StatsSummary todaySummary = today.summary;
    expect(todaySummary, isA<DaySummary>());
    expect((todaySummary as DaySummary).total, const Duration(hours: 2));
    expect(todaySummary.sessionCount, 2);

    container.read(statsSelectionProvider.notifier).previous();
    final StatsViewModel yesterday = await awaitViewModel(
      container,
      (StatsViewModel vm) =>
          vm.selection.selectedDate == const DateOnly(2026, 11, 8) &&
          !vm.isRefreshing,
    );
    expect(yesterday.label, 'Yesterday');
    expect(yesterday.canGoNext, isTrue);
    expect((yesterday.summary as DaySummary).total, const Duration(hours: 1));
    expect((yesterday.summary as DaySummary).sessionCount, 1);
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('repository errors surface as AsyncError', () async {
    final ProviderContainer container = await readyContainer(
      repository: _FailingStatsRepository(),
    );
    final Completer<AsyncValue<StatsViewModel>> completer =
        Completer<AsyncValue<StatsViewModel>>();
    final ProviderSubscription<AsyncValue<StatsViewModel>> subscription =
        container.listen(statsViewModelProvider, (
          _,
          AsyncValue<StatsViewModel> next,
        ) {
          if (!completer.isCompleted && next.hasError) {
            completer.complete(next);
          }
        }, fireImmediately: true);
    addTearDown(subscription.close);

    final AsyncValue<StatsViewModel> error = await completer.future.timeout(
      const Duration(seconds: 10),
    );
    expect(error, isA<AsyncError<StatsViewModel>>());
    expect(error.error, isA<StateError>());
  }, timeout: const Timeout(Duration(seconds: 20)));
}