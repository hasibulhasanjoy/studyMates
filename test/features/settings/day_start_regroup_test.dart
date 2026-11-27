import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_providers.dart';
import 'package:studymates/features/logs/presentation/log_providers.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/today_summary.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/db/db_test_utils.dart';
import '../../support/session_seed.dart';
import '../../support/tz_zone_rules.dart';

/// Polls [read] until it carries data matching [matches].
Future<T> waitForData<T>(
  AsyncValue<T> Function() read,
  bool Function(T value) matches,
) async {
  for (int attempt = 0; attempt < 100; attempt++) {
    final AsyncValue<T> async = read();
    if (async is AsyncData<T>) {
      final T value = async.value;
      if (matches(value)) return value;
    }
    await pumpEventQueue();
  }
  fail('provider never matched the expected data');
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test(
    'changing the day start regroups Log, Today and Stats immediately',
    () async {
      final AppDatabase db = openMemoryDb();
      addTearDown(db.close);
      await db.select(db.plans).get();
      final String planId = await defaultPlanId(db);

      final int startedAt = DateTime.utc(
        2026,
        11,
        24,
        1,
        30,
      ).millisecondsSinceEpoch;
      final int endedAt = DateTime.utc(
        2026,
        11,
        24,
        2,
        30,
      ).millisecondsSinceEpoch;
      await seedSession(
        db,
        id: 'late-night',
        planId: planId,
        startedAt: startedAt,
        endedAt: endedAt,
        segments: <(int, int?)>[(startedAt, endedAt)],
      );

      final int nowMs = DateTime.utc(2026, 11, 24, 12).millisecondsSinceEpoch;
      final ProviderContainer container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(() => nowMs),
          zoneRulesProvider.overrideWithValue(TzZoneRules(tz.UTC)),
        ],
      );
      addTearDown(container.dispose);

      // Keep the auto-dispose providers alive while the setting changes.
      addTearDown(container.listen(logViewProvider, (_, __) {}).close);
      addTearDown(container.listen(todaySummaryProvider, (_, __) {}).close);
      addTearDown(container.listen(statsDataProvider, (_, __) {}).close);

      final LogViewState beforeLog = await waitForData<LogViewState>(
        () => container.read(logViewProvider),
        (LogViewState view) => view.groups.isNotEmpty,
      );
      expect(beforeLog.groups.single.studyDay, const DateOnly(2026, 11, 24));
      expect(beforeLog.groups.single.total, const Duration(hours: 1));

      final TodaySummary beforeToday = await waitForData<TodaySummary>(
        () => container.read(todaySummaryProvider),
        (TodaySummary summary) => summary.totalMs > 0,
      );
      expect(beforeToday.totalMs, const Duration(hours: 1).inMilliseconds);

      final StatsResult beforeStats = await waitForData<StatsResult>(
        () => container.read(statsDataProvider),
        (StatsResult result) => result.totalMs > 0,
      );
      expect(beforeStats.totalMs, const Duration(hours: 1).inMilliseconds);
      expect(beforeStats.sessionCount, 1);

      // The write must flow through the repository stream; no manual refresh.
      await container
          .read(settingsRepositoryProvider)
          .setDayStartMinutes(4 * 60);

      final LogViewState afterLog = await waitForData<LogViewState>(
        () => container.read(logViewProvider),
        (LogViewState view) =>
            view.groups.length == 1 &&
            view.groups.single.studyDay == const DateOnly(2026, 11, 23),
      );
      expect(afterLog.groups.single.studyDay, const DateOnly(2026, 11, 23));
      expect(afterLog.groups.single.total, const Duration(hours: 1));

      final TodaySummary afterToday = await waitForData<TodaySummary>(
        () => container.read(todaySummaryProvider),
        (TodaySummary summary) => summary.totalMs == 0,
      );
      expect(afterToday.totalMs, 0);

      final StatsResult afterStats = await waitForData<StatsResult>(
        () => container.read(statsDataProvider),
        (StatsResult result) => result.totalMs == 0,
      );
      expect(afterStats.totalMs, 0);
      expect(afterStats.sessionCount, 0);
      expect(
        afterStats.window.startMs,
        beforeStats.window.startMs + const Duration(hours: 4).inMilliseconds,
      );
      expect(
        afterStats.window.endMs,
        beforeStats.window.endMs + const Duration(hours: 4).inMilliseconds,
      );
      expect(container.read(dayStartMinutesProvider), 4 * 60);
    },
  );

  test('the day start persists across a database reopen', () async {
    final Directory dir = Directory.systemTemp.createTempSync(
      'studymates_day_start_',
    );
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final String path = '${dir.path}/settings.sqlite';

    final AppDatabase first = AppDatabase(NativeDatabase(File(path)));
    await SettingsRepositoryImpl(first).setDayStartMinutes(4 * 60);
    await first.close();

    final AppDatabase second = AppDatabase(NativeDatabase(File(path)));
    addTearDown(second.close);
    final settings = await SettingsRepositoryImpl(second).read();
    expect(settings.dayStartMinutes, 4 * 60);
  });
}
