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
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/day_detail.dart';
import 'package:studymates/features/dashboard/domain/month_heatmap_data.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/features/dashboard/domain/stats_repository.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/dashboard/domain/week_chart_data.dart';
import 'package:studymates/features/dashboard/presentation/providers/day_detail_providers.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_providers.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../../support/session_seed.dart';
import '../../../../support/tz_zone_rules.dart';

late TzZoneRules utc;

int at(int year, int month, int day, int hour, int minute) {
  return utc.fromWallClock(DateOnly(year, month, day), hour * 60 + minute);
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

/// Waits until the Day Detail stream emits a value matching [test].
Future<DayDetail> awaitDetail(
  ProviderContainer container,
  String key,
  bool Function(DayDetail detail) test,
) {
  final Completer<DayDetail> completer = Completer<DayDetail>();
  final ProviderSubscription<AsyncValue<DayDetail>> subscription = container
      .listen<AsyncValue<DayDetail>>(dayDetailProvider(key), (
        _,
        AsyncValue<DayDetail> next,
      ) {
        final DayDetail? value = next.value;
        if (!completer.isCompleted && value != null && test(value)) {
          completer.complete(value);
        }
      }, fireImmediately: true);
  return completer.future
      .timeout(const Duration(seconds: 5))
      .whenComplete(subscription.close);
}

/// Waits until the Stats Day result emits a value matching [test].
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
      .timeout(const Duration(seconds: 5))
      .whenComplete(subscription.close);
}

void main() {
  late AppDatabase db;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.doWhenOpened((_) async {});
  });

  tearDown(() async {
    await db.close();
  });

  ProviderContainer newContainer({StatsRepository? repository}) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        zoneRulesProvider.overrideWithValue(utc),
        clockProvider.overrideWithValue(() => at(2026, 11, 10, 12, 0)),
        if (repository != null)
          statsRepositoryProvider.overrideWith((ref) => repository),
      ],
    );
    addTearDown(container.dispose);
    // Keep the settings stream listened while it loads; a bare future read is
    // disposed before the first event on this Riverpod version.
    final ProviderSubscription<AsyncValue<AppSettings>> settingsSub = container
        .listen(appSettingsProvider, (_, __) {}, fireImmediately: true);
    addTearDown(settingsSub.close);
    return container;
  }

  Future<ProviderContainer> readyContainer({
    StatsRepository? repository,
  }) async {
    final ProviderContainer container = newContainer(repository: repository);
    await container
        .read(appSettingsProvider.future)
        .timeout(const Duration(seconds: 5));
    return container;
  }

  Future<void> seedDefaults() async {
    await seedPlan(db, id: 'p1', name: 'Plan Alpha');
    await seedSubject(db, id: 'math', planId: 'p1', name: 'Math');
  }

  test('an empty day maps to an empty DayDetail', () async {
    final ProviderContainer container = await readyContainer();

    final DayDetail detail = await awaitDetail(
      container,
      '2026-11-10',
      (DayDetail d) => d.isEmpty,
    );

    expect(detail.studyDate, const DateOnly(2026, 11, 10));
    expect(detail.total, Duration.zero);
    expect(detail.sessionCount, 0);
    expect(detail.sessions, isEmpty);
    expect(detail.barSegments, isEmpty);
  });

  test('the total and sessions match the Stats Day result', () async {
    await seedDefaults();
    await seedSession(
      db,
      id: 'today',
      planId: 'p1',
      subjectId: 'math',
      startedAt: at(2026, 11, 10, 9, 0),
      endedAt: at(2026, 11, 10, 10, 30),
      segments: <(int, int?)>[
        (at(2026, 11, 10, 9, 0), at(2026, 11, 10, 10, 30)),
      ],
    );
    // Outside the selected study day.
    await seedSession(
      db,
      id: 'yesterday',
      planId: 'p1',
      startedAt: at(2026, 11, 9, 9, 0),
      endedAt: at(2026, 11, 9, 10, 0),
      segments: <(int, int?)>[
        (at(2026, 11, 9, 9, 0), at(2026, 11, 9, 10, 0)),
      ],
    );

    final ProviderContainer container = await readyContainer();
    final StatsResult stats = await awaitStats(
      container,
      (StatsResult result) => result.window.kind == StatsRangeKind.day,
    );
    final DayDetail detail = await awaitDetail(
      container,
      '2026-11-10',
      (DayDetail d) => d.sessionCount == 1,
    );

    expect(detail.total.inMilliseconds, stats.totalMs);
    expect(detail.sessionCount, stats.sessionCount);
    expect(detail.sessions.single.id, 'today');
    expect(detail.total, const Duration(minutes: 90));
    expect(detail.barSegments.single.label, 'Math');
    expect(detail.barSegments.single.total, const Duration(minutes: 90));
  });

  test('re-emits after insert, edit, rename and delete', () async {
    await seedDefaults();
    final ProviderContainer container = await readyContainer();
    const String key = '2026-11-10';

    final ProviderSubscription<AsyncValue<DayDetail>> live = container.listen(
      dayDetailProvider(key),
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(live.close);

    await awaitDetail(container, key, (DayDetail d) => d.isEmpty);

    await seedSession(
      db,
      id: 's1',
      planId: 'p1',
      subjectId: 'math',
      startedAt: at(2026, 11, 10, 9, 0),
      endedAt: at(2026, 11, 10, 9, 30),
      segments: <(int, int?)>[
        (at(2026, 11, 10, 9, 0), at(2026, 11, 10, 9, 30)),
      ],
    );
    final DayDetail inserted = await awaitDetail(
      container,
      key,
      (DayDetail d) => d.sessionCount == 1,
    );
    expect(inserted.sessions.single.note, isNull);
    expect(inserted.total, const Duration(minutes: 30));

    await container
        .read(sessionEditRepositoryProvider)
        .saveEditedSession(
          SessionEditInput(
            sessionId: 's1',
            planId: 'p1',
            subjectId: 'math',
            note: 'edited',
            segments: <EditedSegment>[
              EditedSegment(
                startAt: at(2026, 11, 10, 9, 0),
                endAt: at(2026, 11, 10, 9, 30),
              ),
            ],
          ),
        );
    final DayDetail edited = await awaitDetail(
      container,
      key,
      (DayDetail d) => d.sessions.single.note == 'edited',
    );
    expect(edited.total, const Duration(minutes: 30));

    await (db.update(db.plans)..where((t) => t.id.equals('p1'))).write(
      const PlansCompanion(name: Value<String>('Renamed Plan')),
    );
    final DayDetail renamedPlan = await awaitDetail(
      container,
      key,
      (DayDetail d) => d.sessions.single.planName == 'Renamed Plan',
    );
    expect(renamedPlan.barSegments.single.planName, 'Renamed Plan');

    await (db.update(db.subjects)..where((t) => t.id.equals('math'))).write(
      const SubjectsCompanion(name: Value<String>('Renamed Math')),
    );
    final DayDetail renamedSubject = await awaitDetail(
      container,
      key,
      (DayDetail d) => d.sessions.single.subjectName == 'Renamed Math',
    );
    expect(renamedSubject.barSegments.single.label, 'Renamed Math');

    await container.read(sessionEditRepositoryProvider).deleteSession('s1');
    final DayDetail deleted = await awaitDetail(
      container,
      key,
      (DayDetail d) => d.isEmpty,
    );
    expect(deleted.total, Duration.zero);
  });

  test('a day-start change re-buckets the same session', () async {
    await seedDefaults();
    await seedSession(
      db,
      id: 'early',
      planId: 'p1',
      startedAt: at(2026, 11, 10, 1, 30),
      endedAt: at(2026, 11, 10, 2, 0),
      segments: <(int, int?)>[
        (at(2026, 11, 10, 1, 30), at(2026, 11, 10, 2, 0)),
      ],
    );
    final ProviderContainer container = await readyContainer();

    final DayDetail before = await awaitDetail(
      container,
      '2026-11-10',
      (DayDetail d) => d.sessionCount == 1,
    );
    expect(before.sessions.single.id, 'early');

    await container.read(settingsRepositoryProvider).setDayStartMinutes(4 * 60);

    final DayDetail after = await awaitDetail(
      container,
      '2026-11-10',
      (DayDetail d) => d.isEmpty,
    );
    expect(after.studyDate, const DateOnly(2026, 11, 10));

    final DayDetail previous = await awaitDetail(
      container,
      '2026-11-09',
      (DayDetail d) => d.sessionCount == 1,
    );
    expect(previous.sessions.single.id, 'early');
    expect(previous.total, const Duration(minutes: 30));
  });

  test('RUNNING and PAUSED sessions never enter Day Detail', () async {
    await seedDefaults();
    final ProviderContainer container = await readyContainer();
    const String key = '2026-11-10';

    final ProviderSubscription<AsyncValue<DayDetail>> live = container.listen(
      dayDetailProvider(key),
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(live.close);
    await awaitDetail(container, key, (DayDetail d) => d.isEmpty);

    await seedSession(
      db,
      id: 'running',
      planId: 'p1',
      startedAt: at(2026, 11, 10, 9, 0),
      status: dbconv.SessionStatus.running,
      segments: <(int, int?)>[(at(2026, 11, 10, 9, 0), null)],
    );
    await seedSession(
      db,
      id: 'paused',
      planId: 'p1',
      startedAt: at(2026, 11, 10, 10, 0),
      status: dbconv.SessionStatus.paused,
      segments: <(int, int?)>[
        (at(2026, 11, 10, 10, 0), at(2026, 11, 10, 10, 10)),
        (at(2026, 11, 10, 10, 20), null),
      ],
    );

    await Future<void>.delayed(const Duration(milliseconds: 200));
    final DayDetail detail = container
        .read(dayDetailProvider(key))
        .requireValue;
    expect(detail.isEmpty, isTrue);
    expect(detail.sessions, isEmpty);
  });

  test('an invalid key falls back to the current study day', () async {
    await seedDefaults();
    await seedSession(
      db,
      id: 'today',
      planId: 'p1',
      startedAt: at(2026, 11, 10, 9, 0),
      endedAt: at(2026, 11, 10, 9, 30),
      segments: <(int, int?)>[
        (at(2026, 11, 10, 9, 0), at(2026, 11, 10, 9, 30)),
      ],
    );
    final ProviderContainer container = await readyContainer();

    expect(
      container.read(dayDetailDateProvider('2026-11-10')),
      const DateOnly(2026, 11, 10),
    );
    expect(
      container.read(dayDetailDateProvider('2026-02-30')),
      const DateOnly(2026, 11, 10),
    );
    expect(
      container.read(dayDetailDateProvider('not-a-date')),
      const DateOnly(2026, 11, 10),
    );

    final DayDetail detail = await awaitDetail(
      container,
      'not-a-date',
      (DayDetail d) => d.sessionCount == 1,
    );
    expect(detail.studyDate, const DateOnly(2026, 11, 10));
    expect(detail.sessions.single.id, 'today');
  });

  test('Week and Month entry points build the same provider key', () async {
    await seedDefaults();
    await seedSession(
      db,
      id: 's1',
      planId: 'p1',
      startedAt: at(2026, 11, 10, 9, 0),
      endedAt: at(2026, 11, 10, 9, 30),
      segments: <(int, int?)>[
        (at(2026, 11, 10, 9, 0), at(2026, 11, 10, 9, 30)),
      ],
    );
    final ProviderContainer container = await readyContainer();

    // The T-29 bar and the T-30 heatmap cell both carry a date-only DateTime.
    final WeekChartDay weekDay = WeekChartDay(
      date: DateTime(2026, 11, 10),
      totalMs: 0,
      segments: const <WeekChartSegment>[],
      isSelectedEnd: false,
    );
    final HeatmapCell monthCell = HeatmapCell(
      date: DateTime(2026, 11, 10),
      totalMs: 0,
      level: 0,
      isToday: false,
      isFuture: false,
    );
    final String weekKey = dayDetailDateKey(weekDay.date);
    final String monthKey = dayDetailDateKey(monthCell.date!);
    expect(weekKey, monthKey);
    expect(weekKey, '2026-11-10');

    final DayDetail fromWeek = await awaitDetail(
      container,
      weekKey,
      (DayDetail d) => d.sessionCount == 1,
    );
    final DayDetail fromMonth = await awaitDetail(
      container,
      monthKey,
      (DayDetail d) => d.sessionCount == 1,
    );

    expect(fromWeek.studyDate, fromMonth.studyDate);
    expect(fromWeek.total, fromMonth.total);
    expect(fromWeek.sessions.single.id, fromMonth.sessions.single.id);
    expect(fromWeek.total, const Duration(minutes: 30));
  });

  test('repository errors surface as AsyncError', () async {
    final ProviderContainer container = await readyContainer(
      repository: _FailingStatsRepository(),
    );
    final ProviderSubscription<AsyncValue<DayDetail>> live = container.listen(
      dayDetailProvider('2026-11-10'),
      (_, __) {},
      fireImmediately: true,
    );
    addTearDown(live.close);

    await expectLater(
      container.read(dayDetailProvider('2026-11-10').future),
      throwsA(isA<StateError>()),
    );
  });
}