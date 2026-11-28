@Timeout(Duration(seconds: 90))
library;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/dashboard/data/drift_stats_repository.dart';
import 'package:studymates/features/dashboard/domain/entity_totals.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_selection_provider.dart';
import 'package:studymates/features/dashboard/presentation/stats_screen.dart';
import 'package:studymates/features/dashboard/presentation/widgets/day_timeline.dart';
import 'package:studymates/features/dashboard/presentation/widgets/month_heatmap.dart';
import 'package:studymates/features/dashboard/presentation/widgets/week_bar_chart.dart';
import 'package:studymates/features/logs/data/drift_log_repository.dart';
import 'package:studymates/features/logs/domain/log_repository.dart';
import 'package:studymates/features/logs/presentation/log_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../support/tz_zone_rules.dart';
import '../support/year_seed.dart';

/// T-39 step 4: performance with a year of seeded data (spec §16:
/// "Dashboard renders in under 1 second with a year of data, about 5000
/// segments").
///
/// The T-27 benchmark (`stats_benchmark_test.dart`) already times the
/// Stats query plus the calculator. This file covers the other paths that
/// touch a full year: the lifetime totals behind Library/Plan/Subject, the
/// first Log page, and the real Stats screen building Day, Week and Month
/// from real in-memory Drift. Host timings are a lower bound for a phone;
/// the on-device check stays on the manual checklist.
const int kBudgetMs = 1000;
const DateOnly anchor = DateOnly(2026, 11, 30);

int median(List<int> values) {
  final List<int> sorted = List<int>.of(values)..sort();
  return sorted[sorted.length ~/ 2];
}

void main() {
  late TzZoneRules utc;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  test('lifetime totals and the first Log page stay under 1 s', () async {
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await seedYearOfSessions(db, zone: utc, anchor: anchor);

    final DriftStatsRepository stats = DriftStatsRepository(db);
    final LogRepository logs = DriftLogRepository(db);

    Future<(int, EntityTotals)> lifetimeOnce() async {
      final Stopwatch watch = Stopwatch()..start();
      final List<StatsSession> sessions = await stats
          .watchAllCompleted()
          .first;
      final EntityTotals totals = EntityTotals.fromSessions(
        sessions: sessions,
        dayStartMinutes: 0,
        zone: utc,
      );
      watch.stop();
      return (watch.elapsedMilliseconds, totals);
    }

    Future<(int, LogPage)> logPageOnce() async {
      final Stopwatch watch = Stopwatch()..start();
      final LogPage page = await logs.watchLogPage(limit: kLogPageSize).first;
      watch.stop();
      return (watch.elapsedMilliseconds, page);
    }

    await lifetimeOnce(); // warm-up
    await logPageOnce();

    final List<(int, EntityTotals)> lifetime = <(int, EntityTotals)>[
      await lifetimeOnce(),
      await lifetimeOnce(),
      await lifetimeOnce(),
    ];
    final List<(int, LogPage)> pages = <(int, LogPage)>[
      await logPageOnce(),
      await logPageOnce(),
      await logPageOnce(),
    ];

    final int lifetimeMs = median(lifetime.map((r) => r.$1).toList());
    final int logMs = median(pages.map((r) => r.$1).toList());
    stdout.writeln(
      '[perf] lifetime totals over $kYearSessionCount sessions: '
      '$lifetimeMs ms (median of 3)',
    );
    stdout.writeln(
      '[perf] first Log page ($kLogPageSize + 1 rows): $logMs ms (median of 3)',
    );

    final EntityTotals totals = lifetime.first.$2;
    expect(totals.allTimeMs, greaterThan(0));
    expect(totals.planTotalMs.length, kYearPlans.length);
    expect(
      totals.planTotalMs.values.fold<int>(0, (int a, int b) => a + b),
      totals.allTimeMs,
    );
    expect(pages.first.$2.items, hasLength(kLogPageSize + 1));
    expect(pages.first.$2.hasMore, isTrue);

    for (final (int ms, _) in lifetime) {
      expect(ms, lessThan(kBudgetMs));
    }
    for (final (int ms, _) in pages) {
      expect(ms, lessThan(kBudgetMs));
    }
  });

  testWidgets('Stats Day, Week and Month render a year of data under 1 s', (
    WidgetTester tester,
  ) async {
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await seedYearOfSessions(db, zone: utc, anchor: anchor);

    final int nowMs = DateTime.utc(2026, 11, 30, 23).millisecondsSinceEpoch;
    final GoRouter router = GoRouter(
      initialLocation: AppRoutes.stats,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.stats,
          builder: (BuildContext context, GoRouterState state) =>
              const StatsScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    /// Pumps 10 ms frames until [loaded] is on screen; returns wall ms.
    Future<int> pumpUntil(Finder loaded, Future<void> Function() start) async {
      final Stopwatch watch = Stopwatch()..start();
      await start();
      for (int i = 0; i < 200 && loaded.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      watch.stop();
      expect(loaded, findsOneWidget);
      return watch.elapsedMilliseconds;
    }

    final int dayMs = await pumpUntil(
      find.byType(DayTimelineView),
      () => tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => nowMs),
            zoneRulesProvider.overrideWithValue(utc),
            dayStartMinutesProvider.overrideWithValue(0),
          ],
          child: MaterialApp.router(theme: lightTheme, routerConfig: router),
        ),
      ),
    );

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(StatsScreen)),
    );
    Future<void> switchTo(StatsRangeKind kind) async {
      container.read(statsSelectionProvider.notifier).setMode(kind);
      await tester.pump();
    }

    final int weekMs = await pumpUntil(
      find.byType(WeekBarChart),
      () => switchTo(StatsRangeKind.week),
    );
    final int monthMs = await pumpUntil(
      find.byType(MonthHeatmap),
      () => switchTo(StatsRangeKind.month),
    );
    // Day again, now that the widget code is compiled: the cold figure
    // above is dominated by debug-mode JIT compilation of the whole tree,
    // which an AOT release build does not pay.
    final int dayWarmMs = await pumpUntil(
      find.byType(DayTimelineView),
      () => switchTo(StatsRangeKind.day),
    );

    stdout.writeln(
      '[perf] Stats screen with a year of data: Day cold $dayMs ms '
      '(first build, debug JIT), Week $weekMs ms, Month $monthMs ms, '
      'Day warm $dayWarmMs ms',
    );

    // Let the count-up and chart animations finish, then unmount and flush
    // the zero-duration timers drift schedules when a stream query closes.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));

    expect(dayWarmMs, lessThan(kBudgetMs));
    expect(weekMs, lessThan(kBudgetMs));
    expect(monthMs, lessThan(kBudgetMs));
  });
}
