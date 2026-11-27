@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/core/widgets/app_empty_state.dart';
import 'package:studymates/core/widgets/app_error_state.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';

import 'package:studymates/core/filters/presentation/session_filter_bar.dart';
import 'package:studymates/core/filters/presentation/session_filter_notifier.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/features/dashboard/domain/stats_repository.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/dashboard/presentation/providers/stats_providers.dart';
import 'package:studymates/features/dashboard/presentation/stats_screen.dart';
import 'package:studymates/features/dashboard/presentation/widgets/day_timeline.dart';
import 'package:studymates/features/dashboard/presentation/widgets/month_heatmap.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_empty_state.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_mode_selector.dart';
import 'package:studymates/features/dashboard/presentation/widgets/week_bar_chart.dart';
import 'package:studymates/features/recovery/presentation/providers/pending_session_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../helpers/fake_clock.dart';
import '../../../support/session_seed.dart';
import '../../../support/tz_zone_rules.dart';

int at(int month, int day, int hour, int minute) =>
    DateTime.utc(2026, month, day, hour, minute).millisecondsSinceEpoch;

/// Fails every Stats query with [error].
final class _FailingStatsRepository implements StatsRepository {
  _FailingStatsRepository(this.error);

  final Object error;

  @override
  Stream<List<StatsSession>> watchCompletedSessions(
    StatsRangeWindow window, {
    SessionCriteria criteria = SessionCriteria.none,
  }) {
    return Stream<List<StatsSession>>.error(error);
  }

  @override
  Stream<List<StatsSession>> watchAllCompleted() {
    return Stream<List<StatsSession>>.error(error);
  }

  @override
  Stream<List<StatsSession>> watchRecentCompletedForSubject(
    String subjectId, {
    int limit = 10,
  }) {
    return Stream<List<StatsSession>>.error(error);
  }
}

/// Never emits, so the screen stays in its first-load state.
final class _SilentStatsRepository implements StatsRepository {
  final StreamController<List<StatsSession>> _controller =
      StreamController<List<StatsSession>>();

  @override
  Stream<List<StatsSession>> watchCompletedSessions(
    StatsRangeWindow window, {
    SessionCriteria criteria = SessionCriteria.none,
  }) {
    return _controller.stream;
  }

  @override
  Stream<List<StatsSession>> watchAllCompleted() => _controller.stream;

  @override
  Stream<List<StatsSession>> watchRecentCompletedForSubject(
    String subjectId, {
    int limit = 10,
  }) {
    return _controller.stream;
  }

  Future<void> dispose() => _controller.close();
}

IconButton navButton(WidgetTester tester, String tooltip) {
  return tester.widget<IconButton>(
    find.ancestor(
      of: find.byTooltip(tooltip),
      matching: find.byType(IconButton),
    ),
  );
}

Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  late ZoneRules utc;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  Future<AppDatabase> pumpStats(
    WidgetTester tester, {
    required List<String> visited,
    StatsRepository? repository,
    PendingSessionInfo? pending,
    bool seedSessions = true,
    int dayStartMinutes = 0,
  }) async {
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    await db.select(db.plans).get(); // opens and seeds the default plan

    await seedPlan(db, id: 'plan-a', name: 'Plan Alpha');
    await seedSubject(db, id: 'subject-math', planId: 'plan-a', name: 'Math');
    await seedPlan(db, id: 'plan-b', name: 'Plan Beta', color: 0xFFF2705E);
    await seedSubject(
      db,
      id: 'subject-english',
      planId: 'plan-b',
      name: 'English',
    );

    if (seedSessions) {
      // Today (Thu 12 Nov): 09:00-10:30, Math.
      await seedSession(
        db,
        id: 'today',
        planId: 'plan-a',
        subjectId: 'subject-math',
        startedAt: at(11, 12, 9, 0),
        endedAt: at(11, 12, 10, 30),
        segments: <(int, int?)>[(at(11, 12, 9, 0), at(11, 12, 10, 30))],
      );
      // This week (Tue 10 Nov): 08:00-09:00, English.
      await seedSession(
        db,
        id: 'week',
        planId: 'plan-b',
        subjectId: 'subject-english',
        startedAt: at(11, 10, 8, 0),
        endedAt: at(11, 10, 9, 0),
        segments: <(int, int?)>[(at(11, 10, 8, 0), at(11, 10, 9, 0))],
      );
      // Earlier this month (Mon 2 Nov): 07:00-08:00, no subject.
      await seedSession(
        db,
        id: 'month',
        planId: 'plan-a',
        startedAt: at(11, 2, 7, 0),
        endedAt: at(11, 2, 8, 0),
        segments: <(int, int?)>[(at(11, 2, 7, 0), at(11, 2, 8, 0))],
      );
    }

    final FakeClock clock = FakeClock(at(11, 12, 12, 0));
    final GoRouter router = GoRouter(
      initialLocation: AppRoutes.stats,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.stats,
          builder: (BuildContext context, GoRouterState state) =>
              const StatsScreen(),
        ),
        GoRoute(
          path: AppRoutes.today,
          builder: (BuildContext context, GoRouterState state) {
            visited.add(AppRoutes.today);
            return const Scaffold(body: Center(child: Text('today page')));
          },
        ),
        GoRoute(
          path: AppRoutes.sessionNew,
          builder: (BuildContext context, GoRouterState state) {
            visited.add(AppRoutes.sessionNew);
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => context.pop(true),
                  child: const Text('manual add'),
                ),
              ),
            );
          },
        ),
        GoRoute(
          path: '${AppRoutes.setEndTime}/:sessionId',
          builder: (BuildContext context, GoRouterState state) {
            visited.add(
              AppRoutes.setEndTimePath(state.pathParameters['sessionId']!),
            );
            return const Scaffold(body: Text('recovery'));
          },
        ),
        GoRoute(
          path: '${AppRoutes.dayDetail}/:date',
          builder: (BuildContext context, GoRouterState state) {
            final String date = state.pathParameters['date']!;
            visited.add(AppRoutes.dayDetailPath(date));
            return Scaffold(body: Text('day $date'));
          },
        ),
        GoRoute(
          path: '${AppRoutes.sessionDetail}/:sessionId',
          builder: (BuildContext context, GoRouterState state) {
            final String id = state.pathParameters['sessionId']!;
            visited.add(AppRoutes.sessionDetailPath(id));
            return Scaffold(body: Text('session $id'));
          },
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(clock.call),
          zoneRulesProvider.overrideWithValue(utc),
          dayStartMinutesProvider.overrideWithValue(dayStartMinutes),
          if (repository != null)
            statsRepositoryProvider.overrideWithValue(repository),
          if (pending != null)
            pendingSessionProvider.overrideWithValue(pending),
        ],
        child: MaterialApp.router(theme: lightTheme, routerConfig: router),
      ),
    );

    await tester.pump();
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }

    // Let the summary count-up finish so totals are final (A-5).
    await tester.pump(const Duration(milliseconds: 700));

    addTearDown(() async {
      router.dispose();
      await db.close();
    });
    return db;
  }

  testWidgets('shows Day for today with summary and breakdown', (
    WidgetTester tester,
  ) async {
    final List<String> visited = <String>[];
    await pumpStats(tester, visited: visited);

    expect(find.text(kStatsTitle), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);
    expect(find.text('Week'), findsOneWidget);
    expect(find.text('Month'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('1h 30m'), findsNWidgets(2));
    expect(find.text('1 session'), findsOneWidget);
    expect(find.text('Plan Alpha'), findsOneWidget);
    expect(find.text('Math'), findsNothing);
    expect(find.byType(MonthHeatmap), findsNothing);

    final Finder session = find.byKey(
      const ValueKey<String>('day-session-today'),
    );
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (session.evaluate().isNotEmpty) break;
    }
    expect(find.text('Sessions'), findsOneWidget);
    expect(find.text('Plan Alpha \u203A Math'), findsOneWidget);
    expect(find.text('9:00 AM \u2013 10:30 AM \u00B7 1h 30m'), findsOneWidget);

    await tester.ensureVisible(session);
    await tester.pump();
    await tester.tap(session);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(visited, contains('/session/today'));

    await unmount(tester);
  });

  testWidgets('Day timeline honours the configured day start', (
    WidgetTester tester,
  ) async {
    final List<String> visited = <String>[];
    await pumpStats(tester, visited: visited, dayStartMinutes: 240);

    final Finder timelineFinder = find.byType(DayTimelineView);
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (timelineFinder.evaluate().isNotEmpty) break;
    }
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }

    expect(timelineFinder, findsOneWidget);
    expect(
      find.text(DateFormat.j().format(DateTime.utc(2026, 11, 12, 4))),
      findsOneWidget,
    );

    final Rect timelineRect = tester.getRect(timelineFinder);
    final Rect block = tester.getRect(
      find.byKey(const ValueKey<String>('timeline-block-today-seg-0')),
    );
    expect(
      (block.left - timelineRect.left) / timelineRect.width,
      closeTo(5 / 24, 0.01),
    );
    expect(block.width / timelineRect.width, closeTo(1.5 / 24, 0.01));
    expect(find.text('continues past day end'), findsNothing);

    await unmount(tester);
  });

  testWidgets('switching Week and Month reloads the matching range', (
    WidgetTester tester,
  ) async {
    await pumpStats(tester, visited: <String>[]);

    await tester.tap(find.text('Week'));
    await tester.pump();
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('6 Nov – 12 Nov'), findsOneWidget);
    expect(find.text('Daily average'), findsOneWidget);
    expect(find.text('1h 15m'), findsOneWidget);
    expect(find.text('Thu 12 Nov'), findsOneWidget);
    expect(find.text('Plan Beta'), findsOneWidget);
    expect(find.text('60%'), findsOneWidget);
    expect(find.byType(MonthHeatmap), findsNothing);

    await tester.tap(find.text('Month'));
    await tester.pump();
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('3h 30m'), findsOneWidget);
    expect(find.text('Plan Alpha'), findsOneWidget);
    expect(find.byType(MonthHeatmap), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('Month heatmap sits before the breakdown and opens Day Detail', (
    WidgetTester tester,
  ) async {
    final List<String> visited = <String>[];
    await pumpStats(tester, visited: visited);

    await tester.tap(find.text('Month'));
    await tester.pump();
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.byType(MonthHeatmap).evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.byType(MonthHeatmap), findsOneWidget);
    expect(find.text(kMonthHeatmapEmptyText), findsNothing);

    final double summaryY = tester.getTopLeft(find.text('3h 30m')).dy;
    final double heatmapY = tester.getTopLeft(find.byType(MonthHeatmap)).dy;
    final double breakdownY = tester.getTopLeft(find.text('Breakdown')).dy;
    expect(summaryY, lessThan(heatmapY));
    expect(heatmapY, lessThan(breakdownY));

    final Finder dayTen = find.byKey(
      const ValueKey<String>('heatmap-day-2026-11-10'),
    );
    await tester.ensureVisible(dayTen);
    await tester.pump();
    await tester.tap(dayTen);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(visited, contains('/day/2026-11-10'));
    expect(find.text('day 2026-11-10'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('an empty month shows the empty state instead of the calendar', (
    WidgetTester tester,
  ) async {
    await pumpStats(tester, visited: <String>[]);

    await tester.tap(find.text('Month'));
    await tester.pump();
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.byType(MonthHeatmap).evaluate().isNotEmpty) break;
    }

    await tester.tap(find.byTooltip('Previous'));
    await tester.pump();
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.byType(StatsEmptyState).evaluate().isNotEmpty) break;
    }

    expect(find.text('October 2026'), findsOneWidget);
    expect(find.byType(MonthHeatmap), findsNothing);
    expect(find.byType(StatsEmptyState), findsOneWidget);
    expect(find.text(EmptyStateCopy.statsMonth), findsOneWidget);
    expect(find.text(EmptyStateCopy.goToToday), findsOneWidget);
    expect(find.text('Breakdown'), findsNothing);
    expect(find.text(EmptyStateCopy.startStudying), findsNothing);

    await unmount(tester);
  });

  testWidgets('Week chart totals match the cards and a bar opens Day Detail', (
    WidgetTester tester,
  ) async {
    final List<String> visited = <String>[];
    await pumpStats(tester, visited: visited);

    expect(find.byType(WeekBarChart), findsNothing);

    await tester.tap(find.text('Week'));
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(WeekBarChart), findsOneWidget);
    expect(find.text(kWeekChartTitle), findsOneWidget);
    final BarChartData chart = tester
        .widget<BarChart>(find.byType(BarChart))
        .data;
    expect(chart.barGroups, hasLength(7));
    final double totalMinutes = chart.barGroups.fold(
      0,
      (double sum, BarChartGroupData group) => sum + group.barRods.single.toY,
    );
    expect(totalMinutes, 150);
    expect(chart.barGroups[4].barRods.single.toY, 60);
    expect(chart.barGroups[6].barRods.single.toY, 90);
    expect(chart.barGroups[3].barRods.single.toY, 0);

    await tester.ensureVisible(find.byKey(const Key('weekBarChart')));
    await tester.pump();
    final Rect chartRect = tester.getRect(
      find.byKey(const Key('weekBarChart')),
    );
    final double rodWidth = chart.barGroups.first.barRods.single.width;
    final double plotWidth = chartRect.width - kStatsChartYAxisWidth;
    final double gap = (plotWidth - (7 * rodWidth)) / 8;
    final double x =
        chartRect.left +
        kStatsChartYAxisWidth +
        gap +
        (rodWidth / 2) +
        (6 * (rodWidth + gap));

    await tester.tapAt(Offset(x, chartRect.center.dy));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(visited, contains('/day/2026-11-12'));
    expect(find.text('day 2026-11-12'), findsOneWidget);

    await unmount(tester);
  });
  testWidgets('next is disabled at today and enabled after going back', (
    WidgetTester tester,
  ) async {
    await pumpStats(tester, visited: <String>[]);

    expect(navButton(tester, 'Next').onPressed, isNull);
    await tester.tap(find.byTooltip('Previous'));
    await tester.pump();
    expect(find.text('Yesterday'), findsOneWidget);
    expect(navButton(tester, 'Next').onPressed, isNotNull);

    await tester.tap(find.byTooltip('Next'));
    await tester.pump();
    expect(find.text('Today'), findsOneWidget);
    expect(navButton(tester, 'Next').onPressed, isNull);

    await unmount(tester);
  });

  testWidgets('an empty past day offers Go to today and returns to today', (
    WidgetTester tester,
  ) async {
    final List<String> visited = <String>[];
    await pumpStats(tester, visited: visited);

    await tester.tap(find.byTooltip('Previous'));
    await tester.pump();
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 10));
      if (find.byType(StatsEmptyState).evaluate().isNotEmpty) break;
    }

    expect(find.byType(StatsEmptyState), findsOneWidget);
    expect(find.text(EmptyStateCopy.statsDayOther), findsOneWidget);
    expect(find.text(EmptyStateCopy.goToToday), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);

    await tester.tap(find.text(EmptyStateCopy.goToToday));
    await tester.pump();
    expect(find.text('Today'), findsOneWidget);
    expect(visited, isEmpty);

    await unmount(tester);
  });

  testWidgets('an empty today offers Start studying and opens Today', (
    WidgetTester tester,
  ) async {
    final List<String> visited = <String>[];
    await pumpStats(tester, visited: visited, seedSessions: false);

    expect(find.byType(StatsEmptyState), findsOneWidget);
    expect(find.text(EmptyStateCopy.statsDayToday), findsOneWidget);

    await tester.tap(find.text(EmptyStateCopy.startStudying));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(visited, contains(AppRoutes.today));
    expect(find.text('today page'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('shows progress while the first range loads', (
    WidgetTester tester,
  ) async {
    final _SilentStatsRepository silent = _SilentStatsRepository();
    addTearDown(silent.dispose);
    await pumpStats(tester, visited: <String>[], repository: silent);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('error state offers Retry', (WidgetTester tester) async {
    await pumpStats(
      tester,
      visited: <String>[],
      repository: _FailingStatsRepository(StateError('stats unavailable')),
    );

    expect(find.byType(AppErrorState), findsOneWidget);
    expect(find.text(EmptyStateCopy.errorGeneric), findsOneWidget);
    expect(find.text(EmptyStateCopy.tryAgain), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);

    await tester.tap(find.text(EmptyStateCopy.tryAgain));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(EmptyStateCopy.errorGeneric), findsOneWidget);

    await unmount(tester);
  });

  testWidgets('pending session banner stays above the selector', (
    WidgetTester tester,
  ) async {
    final List<String> visited = <String>[];
    await pumpStats(
      tester,
      visited: visited,
      pending: PendingSessionInfo(
        sessionId: 'pending-1',
        startedAtMs: at(11, 12, 7, 0),
      ),
    );

    expect(find.textContaining('Unfinished session'), findsOneWidget);
    await tester.tap(find.textContaining('Unfinished session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(visited, contains(AppRoutes.setEndTimePath('pending-1')));

    await unmount(tester);
  });

  group('T-33 Stats filters', () {
    ProviderContainer containerOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(StatsScreen)));

    Future<void> settle(WidgetTester tester) async {
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      await tester.pump(const Duration(milliseconds: 700));
    }

    testWidgets('renders the filter bar above the mode selector', (
      WidgetTester tester,
    ) async {
      await pumpStats(tester, visited: <String>[]);

      expect(find.byType(SessionFilterBar), findsOneWidget);
      expect(find.byKey(const Key('filter_chip_date')), findsNothing);
      expect(
        tester
            .widget<FilterChip>(find.byKey(const Key('filter_chip_all')))
            .selected,
        isTrue,
      );
      final double barBottom = tester
          .getBottomLeft(find.byType(SessionFilterBar))
          .dy;
      final double selectorTop = tester
          .getTopLeft(find.byType(StatsModeSelector))
          .dy;
      expect(barBottom, lessThanOrEqualTo(selectorTop));

      await unmount(tester);
    });

    testWidgets(
      'a plan with no matches shows the filtered empty state and clears',
      (WidgetTester tester) async {
        await pumpStats(tester, visited: <String>[]);
        await tester.tap(find.byKey(const Key('filter_chip_plan')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        await tester.tap(find.byKey(const Key('filter_plan_plan-b')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await settle(tester);

        expect(find.byType(AppEmptyState), findsOneWidget);
        expect(find.byType(StatsEmptyState), findsNothing);
        expect(find.text(EmptyStateCopy.statsFiltered), findsOneWidget);
        expect(containerOf(tester).read(statsFilterProvider).planId, 'plan-b');

        await tester.tap(find.text(EmptyStateCopy.clearFilter));
        await settle(tester);

        expect(containerOf(tester).read(statsFilterProvider).isEmpty, isTrue);
        expect(find.byType(AppEmptyState), findsNothing);
        expect(find.text('1h 30m'), findsNWidgets(2));

        await unmount(tester);
      },
    );

    testWidgets('a Week plan filter narrows the cards and breakdown', (
      WidgetTester tester,
    ) async {
      await pumpStats(tester, visited: <String>[]);
      await tester.tap(find.text('Week'));
      await settle(tester);
      expect(find.text('Plan Alpha'), findsOneWidget);
      expect(find.text('Plan Beta'), findsOneWidget);

      containerOf(tester)
          .read(statsFilterProvider.notifier)
          .selectPlan('plan-b');
      await settle(tester);

      expect(find.text('Plan Alpha'), findsNothing);
      expect(find.text('Plan Beta'), findsWidgets);
      expect(find.text('2h 30m'), findsNothing);
      expect(find.text('1h'), findsWidgets);

      await unmount(tester);
    });

    testWidgets('a subject filter narrows the Day total', (
      WidgetTester tester,
    ) async {
      await pumpStats(tester, visited: <String>[]);
      final ProviderContainer container = containerOf(tester);
      container
          .read(statsFilterProvider.notifier)
          .selectSubject('subject-math');
      await settle(tester);

      expect(container.read(statsFilterProvider).subjectId, 'subject-math');
      expect(find.text('1h 30m'), findsNWidgets(2));

      container
          .read(statsFilterProvider.notifier)
          .selectSubject('subject-english');
      await settle(tester);
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text(EmptyStateCopy.statsFiltered), findsOneWidget);

      await unmount(tester);
    });

    testWidgets('a Month filter keeps the calendar visible', (
      WidgetTester tester,
    ) async {
      await pumpStats(tester, visited: <String>[]);
      await tester.tap(find.text('Month'));
      await settle(tester);
      expect(find.byType(MonthHeatmap), findsOneWidget);

      containerOf(tester)
          .read(statsFilterProvider.notifier)
          .selectPlan('plan-b');
      await settle(tester);

      expect(find.byType(MonthHeatmap), findsOneWidget);
      expect(find.byType(AppEmptyState), findsNothing);
      expect(find.text('Plan Alpha'), findsNothing);
      expect(find.text('Plan Beta'), findsWidgets);

      await unmount(tester);
    });
  });
}
