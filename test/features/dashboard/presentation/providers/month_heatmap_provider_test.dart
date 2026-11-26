@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/month_heatmap_data.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/presentation/providers/month_heatmap_provider.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_providers.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_selection_provider.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../../support/session_seed.dart';
import '../../../../support/tz_zone_rules.dart';

late TzZoneRules dhaka;

int dhakaAt(int y, int mo, int d, int h, int mi) =>
    dhaka.fromWallClock(DateOnly(y, mo, d), h * 60 + mi);

int mins(int value) => Duration(minutes: value).inMilliseconds;

Future<MonthHeatmapData> awaitHeatmap(
  ProviderContainer container, {
  bool Function(MonthHeatmapData data)? test,
}) {
  final Completer<MonthHeatmapData> completer = Completer<MonthHeatmapData>();
  final ProviderSubscription<AsyncValue<MonthHeatmapData>> subscription =
      container.listen<AsyncValue<MonthHeatmapData>>(
        monthHeatmapProvider,
        (_, AsyncValue<MonthHeatmapData> next) {
          final MonthHeatmapData? value = next.value;
          if (!completer.isCompleted &&
              value != null &&
              (test == null || test(value))) {
            completer.complete(value);
          }
        },
        fireImmediately: true,
      );
  return completer.future
      .timeout(const Duration(seconds: 10))
      .whenComplete(subscription.close);
}

HeatmapCell cellOn(MonthHeatmapData data, int day) {
  for (final List<HeatmapCell> week in data.weeks) {
    for (final HeatmapCell cell in week) {
      final DateTime? date = cell.date;
      if (date != null &&
          date.year == data.month.year &&
          date.month == data.month.month &&
          date.day == day) {
        return cell;
      }
    }
  }
  fail('No heatmap cell for day $day');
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
    int dayStartMinutes = 0,
    Stream<StatsResult>? statsStream,
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        zoneRulesProvider.overrideWithValue(dhaka),
        clockProvider.overrideWithValue(
          () => clockMs ?? dhakaAt(2026, 11, 15, 12, 0),
        ),
        dayStartMinutesProvider.overrideWithValue(dayStartMinutes),
        if (statsStream != null)
          statsDataProvider.overrideWith((Ref ref) => statsStream),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('month totals map to cells and the busiest day is darkest', () async {
    await seedPlan(db, id: 'p1');
    await seedSession(
      db,
      id: 'a',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 10, 9, 0),
      endedAt: dhakaAt(2026, 11, 10, 11, 30),
      segments: [
        (dhakaAt(2026, 11, 10, 9, 0), dhakaAt(2026, 11, 10, 11, 30)),
      ],
    );
    await seedSession(
      db,
      id: 'b',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 11, 10, 0),
      endedAt: dhakaAt(2026, 11, 11, 10, 30),
      segments: [
        (dhakaAt(2026, 11, 11, 10, 0), dhakaAt(2026, 11, 11, 10, 30)),
      ],
    );

    final ProviderContainer container = newContainer();
    container.read(statsSelectionProvider.notifier).setMode(StatsRangeKind.month);

    final MonthHeatmapData data = await awaitHeatmap(
      container,
      test: (MonthHeatmapData data) =>
          data.busiestDay == DateTime(2026, 11, 10),
    );

    expect(data.month, DateTime(2026, 11, 1));
    expect(data.busiestDayMs, mins(150));
    expect(data.hasData, isTrue);
    expect(data.weeks, hasLength(6));
    expect(cellOn(data, 10).totalMs, mins(150));
    expect(cellOn(data, 10).level, 4);
    expect(cellOn(data, 11).totalMs, mins(30));
    expect(cellOn(data, 11).level, 1);
    expect(cellOn(data, 12).level, 0);
    expect(cellOn(data, 15).isToday, isTrue);
    expect(cellOn(data, 16).isFuture, isTrue);
    expect(cellOn(data, 16).isTappable, isFalse);
  });

  test('a 04:00 day start re-buckets a late-night session', () async {
    await seedPlan(db, id: 'p1');
    // 10 Nov 00:30-01:00 falls before the 04:00 start, so it is study day 9.
    await seedSession(
      db,
      id: 'late',
      planId: 'p1',
      startedAt: dhakaAt(2026, 11, 10, 0, 30),
      endedAt: dhakaAt(2026, 11, 10, 1, 0),
      segments: [
        (dhakaAt(2026, 11, 10, 0, 30), dhakaAt(2026, 11, 10, 1, 0)),
      ],
    );

    final ProviderContainer container = newContainer(
      dayStartMinutes: 4 * 60,
      clockMs: dhakaAt(2026, 11, 10, 12, 0),
    );
    container.read(statsSelectionProvider.notifier).setMode(StatsRangeKind.month);

    final MonthHeatmapData data = await awaitHeatmap(
      container,
      test: (MonthHeatmapData data) =>
          data.busiestDay == DateTime(2026, 11, 9),
    );

    expect(cellOn(data, 9).totalMs, mins(30));
    expect(cellOn(data, 9).level, 4);
    expect(cellOn(data, 10).totalMs, 0);
    expect(cellOn(data, 10).level, 0);
    expect(cellOn(data, 10).isToday, isTrue);
  });

  test('loading and error states pass through unchanged', () async {
    final StreamController<StatsResult> controller =
        StreamController<StatsResult>();
    addTearDown(controller.close);
    final ProviderContainer container = newContainer(
      statsStream: controller.stream,
    );
    final Completer<AsyncValue<MonthHeatmapData>> errored =
        Completer<AsyncValue<MonthHeatmapData>>();
    final ProviderSubscription<AsyncValue<MonthHeatmapData>> subscription =
        container.listen<AsyncValue<MonthHeatmapData>>(
          monthHeatmapProvider,
          (_, AsyncValue<MonthHeatmapData> next) {
            if (next.hasError && !errored.isCompleted) {
              errored.complete(next);
            }
          },
          fireImmediately: true,
        );
    addTearDown(subscription.close);

    expect(
      container.read(monthHeatmapProvider),
      isA<AsyncLoading<MonthHeatmapData>>(),
    );

    final StateError error = StateError('stats unavailable');
    controller.addError(error);
    final AsyncValue<MonthHeatmapData> failure = await errored.future
        .timeout(const Duration(seconds: 10));

    expect(failure, isA<AsyncError<MonthHeatmapData>>());
    expect(failure.error, same(error));
  });
}
