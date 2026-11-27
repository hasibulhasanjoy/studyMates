@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';

import 'package:studymates/core/filters/presentation/resolved_filter_provider.dart';
import 'package:studymates/core/filters/presentation/session_filter_bar.dart';
import 'package:studymates/core/filters/presentation/session_filter_notifier.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/widgets/app_empty_state.dart';
import 'package:studymates/core/widgets/app_error_state.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/core/widgets/settings_action.dart';
import 'package:studymates/features/logs/domain/log_repository.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/logs/presentation/log_providers.dart';
import 'package:studymates/features/logs/presentation/log_screen.dart';
import 'package:studymates/features/logs/presentation/widgets/log_empty_state.dart';
import 'package:studymates/features/logs/presentation/widgets/log_session_row.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../helpers/fake_clock.dart';
import '../../../support/filter_fixture.dart';
import '../../../support/log_test_data.dart';
import '../../../support/tz_zone_rules.dart';

/// A repository whose pages the test emits by hand, one stream per limit.
final class FakeLogRepository implements LogRepository {
  final List<int> limits = <int>[];
  final List<SessionCriteria> seenCriteria = <SessionCriteria>[];
  final List<StreamController<LogPage>> _controllers =
      <StreamController<LogPage>>[];

  @override
  Future<LogSessionItem?> getSession(String sessionId) async => null;

  @override
  Stream<LogPage> watchLogPage({
    required int limit,
    SessionCriteria criteria = SessionCriteria.none,
  }) {
    limits.add(limit);
    seenCriteria.add(criteria);
    final StreamController<LogPage> controller = StreamController<LogPage>();
    _controllers.add(controller);
    return controller.stream;
  }

  /// Emits [page] on the newest stream.
  void emit(LogPage page) => _controllers.last.add(page);

  /// Fails the newest stream with [error].
  void fail(Object error) => _controllers.last.addError(error);

  /// Closes every stream; run after the widget tree is unmounted.
  Future<void> dispose() async {
    for (final StreamController<LogPage> controller in _controllers) {
      await controller.close();
    }
  }
}

LogSessionItem completed(String id, DateTime start, int minutes) {
  return testCompletedItem(
    id: id,
    start: start,
    end: start.add(Duration(minutes: minutes)),
  );
}

void main() {
  late ZoneRules utc;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  final DateTime noon = DateTime.utc(2026, 11, 11, 12);

  Future<FakeLogRepository> pumpLog(
    WidgetTester tester, {
    required List<String> visited,
    ThemeData? theme,
    int dayStartMinutes = 240,
    bool? addResult,
  }) async {
    final FakeLogRepository fake = FakeLogRepository();
    addTearDown(fake.dispose);
    final FakeClock clock = FakeClock(noon.millisecondsSinceEpoch);
    final GoRouter router = GoRouter(
      initialLocation: AppRoutes.log,
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.log,
          builder: (BuildContext context, GoRouterState state) =>
              const LogScreen(),
        ),
        GoRoute(
          path: AppRoutes.sessionNew,
          builder: (BuildContext context, GoRouterState state) {
            visited.add(AppRoutes.sessionNew);
            return Scaffold(
              body: Center(
                child: Builder(
                  builder: (BuildContext context) => TextButton(
                    onPressed: () => Navigator.of(context).pop(addResult),
                    child: const Text('manual add'),
                  ),
                ),
              ),
            );
          },
        ),
        GoRoute(
          path: '/session/:sessionId',
          builder: (BuildContext context, GoRouterState state) {
            final String id = state.pathParameters['sessionId']!;
            visited.add(AppRoutes.sessionDetailPath(id));
            return Scaffold(body: Text('detail $id'));
          },
        ),
        GoRoute(
          path: '${AppRoutes.setEndTime}/:sessionId',
          builder: (BuildContext context, GoRouterState state) {
            final String id = state.pathParameters['sessionId']!;
            visited.add(AppRoutes.setEndTimePath(id));
            return Scaffold(body: Text('recovery $id'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          logRepositoryProvider.overrideWithValue(fake),
          filterPlansProvider.overrideWith(
            (Ref ref) => Stream<List<Plan>>.value(fixturePlans()),
          ),
          filterSubjectsProvider.overrideWith(
            (Ref ref) => Stream<List<Subject>>.value(fixtureSubjects()),
          ),
          clockProvider.overrideWithValue(clock.call),
          zoneRulesProvider.overrideWithValue(utc),
          dayStartMinutesProvider.overrideWithValue(dayStartMinutes),
        ],
        child: MaterialApp.router(
          theme: theme ?? lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    return fake;
  }

  /// Lets stream events and the rebuild they cause settle.
  Future<void> deliver(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  /// Unmounts the screen so the study-day rollover timer is cancelled.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  group('LogScreen', () {
    testWidgets('shows progress until the first page arrives', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);

      expect(fake.limits, <int>[kLogPageSize]);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('groups by study day with day totals and badges', (
      tester,
    ) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);

      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            completed('morning', DateTime.utc(2026, 11, 11, 8), 60),
            completed('late', DateTime.utc(2026, 11, 11, 1, 30), 30),
            completed('older', DateTime.utc(2026, 11, 10, 8), 45),
            testRunningItem(
              id: 'running',
              start: DateTime.utc(2026, 11, 11, 10),
            ),
          ],
          hasMore: false,
        ),
      );
      await deliver(tester);

      // 01:30 on 11 Nov belongs to the study day of 10 Nov (day start 04:00).
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('1h 0m'), findsOneWidget);
      expect(find.text('1h 15m'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Today')).dy,
        lessThan(tester.getTopLeft(find.text('Yesterday')).dy),
      );
      expect(find.byType(LogSessionRow), findsNWidgets(4));
      expect(find.text(kLogIncompleteBadgeLabel), findsOneWidget);

      // The running session sits in Today because it started at 10:00.
      final double runningY = tester
          .getTopLeft(find.textContaining(kLogIncompleteBadgeLabel))
          .dy;
      expect(runningY, lessThan(tester.getTopLeft(find.text('Yesterday')).dy));

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a day from another year shows its year', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);

      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            completed('old', DateTime.utc(2025, 12, 30, 8), 30),
          ],
          hasMore: false,
        ),
      );
      await deliver(tester);

      expect(find.text('Tue, 30 Dec 2025'), findsOneWidget);

      await unmount(tester);
    });

    testWidgets('the empty state adds a session', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);

      fake.emit(LogPage(items: <LogSessionItem>[], hasMore: false));
      await deliver(tester);

      expect(find.byType(LogEmptyState), findsOneWidget);
      expect(find.text(EmptyStateCopy.logEmpty), findsOneWidget);

      await tester.tap(find.text(EmptyStateCopy.addSession));
      await tester.pump();
      expect(visited, <String>[AppRoutes.sessionNew]);

      await unmount(tester);
    });

    testWidgets('the FAB opens the manual add screen', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);
      fake.emit(LogPage(items: <LogSessionItem>[], hasMore: false));
      await deliver(tester);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pump();

      expect(visited, <String>[AppRoutes.sessionNew]);
      await unmount(tester);
    });

    testWidgets('a saved manual session shows a confirmation snackbar', (
      tester,
    ) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(
        tester,
        visited: visited,
        addResult: true,
      );
      fake.emit(LogPage(items: <LogSessionItem>[], hasMore: false));
      await deliver(tester);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('manual add'));
      await tester.pumpAndSettle();

      expect(find.text(kSessionAddedMessage), findsOneWidget);
      expect(find.byType(LogScreen), findsOneWidget);
      expect(visited, <String>[AppRoutes.sessionNew]);

      await unmount(tester);
    });

    testWidgets('a dismissed manual add shows no snackbar', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);
      fake.emit(LogPage(items: <LogSessionItem>[], hasMore: false));
      await deliver(tester);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('manual add'));
      await tester.pumpAndSettle();

      expect(find.text(kSessionAddedMessage), findsNothing);

      await unmount(tester);
    });

    testWidgets('tapping a row opens Session Detail', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);
      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            completed('s7', DateTime.utc(2026, 11, 10, 8), 30),
          ],
          hasMore: false,
        ),
      );
      await deliver(tester);

      await tester.tap(find.byType(LogSessionRow));
      await tester.pump();

      expect(visited, <String>['/session/s7']);
      await unmount(tester);
    });

    testWidgets('tapping the warning badge opens Set end time', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);
      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            testRunningItem(
              id: 'running',
              start: DateTime.utc(2026, 11, 11, 10),
            ),
          ],
          hasMore: false,
        ),
      );
      await deliver(tester);

      await tester.tap(find.text(kLogIncompleteBadgeLabel));
      await tester.pumpAndSettle();

      expect(visited, <String>['/end-time/running']);
      expect(find.text('recovery running'), findsOneWidget);

      await unmount(tester);
    });

    testWidgets('shows a friendly error and retries', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);

      fake.fail(StateError('boom'));
      await deliver(tester);

      expect(find.byType(AppErrorState), findsOneWidget);
      expect(find.text(EmptyStateCopy.errorGeneric), findsOneWidget);
      expect(find.text('boom'), findsNothing);

      await tester.tap(find.text(EmptyStateCopy.tryAgain));
      await deliver(tester);

      expect(fake.limits, <int>[kLogPageSize, kLogPageSize]);

      // The retried stream then delivers the first page.
      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            completed('s1', DateTime.utc(2026, 11, 11, 8), 30),
          ],
          hasMore: false,
        ),
      );
      await deliver(tester);

      expect(find.byType(LogSessionRow), findsOneWidget);
      expect(find.text(EmptyStateCopy.errorGeneric), findsNothing);

      await unmount(tester);
    });

    testWidgets('loads the next page once when scrolled to the end', (
      tester,
    ) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);

      final List<LogSessionItem> days = <LogSessionItem>[
        for (int day = 1; day <= 11; day++)
          completed('d$day', DateTime.utc(2026, 11, day, 8), 30),
      ];
      fake.emit(LogPage(items: days, hasMore: true));
      await deliver(tester);
      expect(fake.limits, <int>[kLogPageSize]);

      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await deliver(tester);
      expect(fake.limits, <int>[kLogPageSize, kLogPageSize * 2]);

      // A second scroll while the bigger page is in flight asks for nothing.
      await tester.drag(find.byType(ListView), const Offset(0, -1000));
      await deliver(tester);
      expect(fake.limits, <int>[kLogPageSize, kLogPageSize * 2]);

      fake.emit(LogPage(items: days, hasMore: false));
      await deliver(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await deliver(tester);
      expect(fake.limits, <int>[kLogPageSize, kLogPageSize * 2]);

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('does not load more when the page has everything', (
      tester,
    ) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);

      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            for (int day = 1; day <= 5; day++)
              completed('d$day', DateTime.utc(2026, 11, day, 8), 30),
          ],
          hasMore: false,
        ),
      );
      await deliver(tester);

      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await deliver(tester);

      expect(fake.limits, <int>[kLogPageSize]);
      await unmount(tester);
    });

    testWidgets('fills in when a page boundary dropped every day', (
      tester,
    ) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);

      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            completed('s1', DateTime.utc(2026, 11, 10, 8), 30),
          ],
          hasMore: true,
        ),
      );
      await deliver(tester);
      await deliver(tester);

      expect(fake.limits, <int>[kLogPageSize, kLogPageSize * 2]);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            completed('s2', DateTime.utc(2026, 11, 11, 8), 30),
            completed('s1', DateTime.utc(2026, 11, 10, 8), 30),
          ],
          hasMore: false,
        ),
      );
      await deliver(tester);

      expect(find.byType(LogSessionRow), findsNWidgets(2));
      expect(find.text('Today'), findsOneWidget);

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('builds only the visible rows of a long history', (
      tester,
    ) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);

      final DateTime base = DateTime.utc(2026, 11, 11, 4);
      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            for (int i = 0; i < 1000; i++)
              completed('s$i', base.add(Duration(minutes: i)), 1),
          ],
          hasMore: false,
        ),
      );
      await deliver(tester);

      expect(find.byType(LogSessionRow).evaluate().length, lessThan(40));

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the app bar title, settings action and FAB', (
      tester,
    ) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);
      fake.emit(LogPage(items: <LogSessionItem>[], hasMore: false));
      await deliver(tester);

      expect(find.text('Log'), findsOneWidget);
      expect(find.byType(SettingsAction), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsOneWidget);

      await unmount(tester);
    });

    testWidgets('renders in the dark theme', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(
        tester,
        visited: visited,
        theme: darkTheme,
      );
      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            completed('s1', DateTime.utc(2026, 11, 11, 8), 30),
          ],
          hasMore: false,
        ),
      );
      await deliver(tester);

      expect(find.text('BCS \u203A English'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('T-33 Log filters', () {
    ProviderContainer containerOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(LogScreen)));

    Future<void> openPlanSheet(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('filter_chip_plan')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
    }

    testWidgets('renders the filter bar above the log list', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);
      fake.emit(
        LogPage(
          items: <LogSessionItem>[
            completed('s1', DateTime.utc(2026, 11, 11, 8), 30),
          ],
          hasMore: false,
        ),
      );
      await deliver(tester);

      expect(find.byType(SessionFilterBar), findsOneWidget);
      expect(find.byKey(const Key('filter_chip_all')), findsOneWidget);
      expect(find.byKey(const Key('filter_chip_date')), findsOneWidget);
      expect(
        tester
            .widget<FilterChip>(find.byKey(const Key('filter_chip_all')))
            .selected,
        isTrue,
      );
      final double barBottom = tester
          .getBottomLeft(find.byType(SessionFilterBar))
          .dy;
      final double rowTop = tester
          .getTopLeft(find.byType(LogSessionRow).first)
          .dy;
      expect(barBottom, lessThanOrEqualTo(rowTop));
      expect(fake.seenCriteria.first, SessionCriteria.none);

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('picking a plan re-queries with the plan criteria', (
      tester,
    ) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);

      await openPlanSheet(tester);
      await tester.tap(find.byKey(const Key('filter_plan_$kBcsPlanId')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      expect(fake.seenCriteria.last.planId, kBcsPlanId);
      expect(fake.seenCriteria.last.subjectId, isNull);
      expect(fake.limits.last, kLogPageSize);
      expect(
        tester
            .widget<FilterChip>(find.byKey(const Key('filter_chip_plan')))
            .selected,
        isTrue,
      );

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a subject filter sends only the subject id', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);
      containerOf(tester)
          .read(logFilterProvider.notifier)
          .selectSubject(kBcsEnglishId);
      await deliver(tester);

      expect(fake.seenCriteria.last.subjectId, kBcsEnglishId);
      expect(fake.seenCriteria.last.planId, isNull);

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a date range uses the 04:00 study-day bounds', (tester) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(
        tester,
        visited: visited,
        dayStartMinutes: 240,
      );
      containerOf(tester)
          .read(logFilterProvider.notifier)
          .setDateRange(DateTime(2026, 11, 10), DateTime(2026, 11, 10));
      await deliver(tester);

      final SessionCriteria criteria = fake.seenCriteria.last;
      expect(
        criteria.startedFromMs,
        DateTime.utc(2026, 11, 10, 4).millisecondsSinceEpoch,
      );
      expect(
        criteria.startedToMsExclusive,
        DateTime.utc(2026, 11, 11, 4).millisecondsSinceEpoch,
      );

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('changing the filter resets paging to the first page', (
      tester,
    ) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);
      final List<LogSessionItem> days = <LogSessionItem>[
        for (int day = 1; day <= 11; day++)
          completed('d$day', DateTime.utc(2026, 11, day, 8), 30),
      ];
      fake.emit(LogPage(items: days, hasMore: true));
      await deliver(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await deliver(tester);
      expect(fake.limits, <int>[kLogPageSize, kLogPageSize * 2]);

      containerOf(tester)
          .read(logFilterProvider.notifier)
          .selectPlan(kBcsPlanId);
      await deliver(tester);

      expect(fake.limits.last, kLogPageSize);
      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrollable.position.pixels, 0);

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'a filtered empty page shows Clear filters, not the Log empty',
      (tester) async {
        final List<String> visited = <String>[];
        final FakeLogRepository fake = await pumpLog(tester, visited: visited);
        final ProviderContainer container = containerOf(tester);
        container.read(logFilterProvider.notifier).selectPlan(kBcsPlanId);
        await deliver(tester);
        fake.emit(LogPage(items: const <LogSessionItem>[], hasMore: false));
        await deliver(tester);

        expect(find.byType(AppEmptyState), findsOneWidget);
        expect(find.text(EmptyStateCopy.logFiltered), findsOneWidget);
        expect(find.byType(LogEmptyState), findsNothing);

        await tester.tap(find.text(EmptyStateCopy.clearFilters));
        await deliver(tester);
        expect(container.read(logFilterProvider).isEmpty, isTrue);

        fake.emit(
          LogPage(
            items: <LogSessionItem>[
              completed('s1', DateTime.utc(2026, 11, 11, 8), 30),
            ],
            hasMore: false,
          ),
        );
        await deliver(tester);
        expect(find.byType(AppEmptyState), findsNothing);
        expect(find.byType(LogSessionRow), findsOneWidget);

        await unmount(tester);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('the All chip clears a plan filter and re-queries', (
      tester,
    ) async {
      final List<String> visited = <String>[];
      final FakeLogRepository fake = await pumpLog(tester, visited: visited);
      final ProviderContainer container = containerOf(tester);
      container.read(logFilterProvider.notifier).selectPlan(kBcsPlanId);
      await deliver(tester);
      expect(fake.seenCriteria.last.planId, kBcsPlanId);

      await tester.tap(find.byKey(const Key('filter_chip_all')));
      await deliver(tester);

      expect(container.read(logFilterProvider).isEmpty, isTrue);
      expect(fake.seenCriteria.last, SessionCriteria.none);

      await unmount(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
