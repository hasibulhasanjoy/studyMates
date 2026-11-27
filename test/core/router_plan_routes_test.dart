import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/router/app_router.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/services/haptics_service.dart';
import 'package:studymates/core/services/wakelock_service.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/logs/presentation/session_detail_screen.dart';
import 'package:studymates/features/plans/data/drift_plan_repository.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/presentation/plan_detail_screen.dart';
import 'package:studymates/features/plans/presentation/subject_detail_screen.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/screens/focus_screen.dart';
import 'package:studymates/features/timer/presentation/subject_picker_providers.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/main.dart';

import '../support/onboarding_test_support.dart';
import 'db/db_test_utils.dart';

class _FakeHaptics implements HapticsService {
  @override
  Future<void> light() async {}
  @override
  Future<void> medium() async {}
}

class _FakeWakelock implements WakelockService {
  @override
  Future<void> enable() async {}
  @override
  Future<void> disable() async {}
}

Plan _plan({String id = 'p1', String name = 'BCS'}) => Plan(
  id: id,
  name: name,
  color: 0xFF5B5BD6,
  icon: 'book',
  isArchived: false,
  isDefault: false,
  createdAt: 0,
  updatedAt: 0,
);

Subject _subject({String id = 's1', String name = 'English'}) => Subject(
  id: id,
  planId: 'p1',
  name: name,
  color: null,
  isArchived: false,
  createdAt: 0,
  updatedAt: 0,
);

final _t0800 = DateTime.utc(2026, 11, 10, 8, 0).millisecondsSinceEpoch;

Session _session() => Session(
  id: 's1',
  planId: 'p1',
  subjectId: 's1',
  startedAt: _t0800,
  endedAt: null,
  status: SessionStatus.running,
  source: SessionSource.timer,
  note: null,
  needsReview: false,
  createdAt: _t0800,
  updatedAt: _t0800,
  segments: [],
);

/// T-10 step 2: the id-keyed detail routes and their path helpers.
void main() {
  group('T-10 step 2: plan detail routes', () {
    late AppDatabase db;

    setUp(() async {
      db = openMemoryDb();
      // Let the seed migration create the default plan ("General").
      await db.select(db.plans).get();
      await markOnboardingDone(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('the path helpers produce the expected strings', () {
      expect(AppRoutes.library, '/library');
      expect(AppRoutes.planDetailPath('p1'), '/library/plan/p1');
      expect(
        AppRoutes.subjectDetailPath('p1', 's1'),
        '/library/plan/p1/subject/s1',
      );
    });

    testWidgets('the Plan Detail route with the seeded General id builds '
        'PlanDetailScreen', (tester) async {
      final plans = await DriftPlanRepository(db).listPlans();
      final general = plans.firstWhere((plan) => plan.isDefault);

      await _pumpApp(tester, db);
      _go(tester, AppRoutes.planDetailPath(general.id));
      await tester.pumpAndSettle();

      expect(find.byType(PlanDetailScreen), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('the Subject Detail route builds SubjectDetailScreen', (
      tester,
    ) async {
      final plans = await DriftPlanRepository(db).listPlans();
      final general = plans.firstWhere((plan) => plan.isDefault);

      await _pumpApp(tester, db);
      _go(tester, AppRoutes.subjectDetailPath(general.id, 'subject-id'));
      await tester.pumpAndSettle();

      expect(find.byType(SubjectDetailScreen), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('navigating with an unknown id does not throw', (tester) async {
      await _pumpApp(tester, db);
      _go(tester, AppRoutes.planDetailPath('does-not-exist'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(PlanDetailScreen), findsOneWidget);
      expect(find.byKey(const Key('plan_detail_not_found')), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('the Session Detail route builds SessionDetailScreen', (
      tester,
    ) async {
      await _pumpApp(tester, db);
      _go(tester, AppRoutes.sessionDetailPath('missing-session'));
      await tester.pumpAndSettle();

      expect(find.byType(SessionDetailScreen), findsOneWidget);
      expect(find.text(ValidationCode.eNotFound.template), findsOneWidget);

      await _unmount(tester);
    });

    testWidgets('manual Add session opens over the Log tab', (tester) async {
      await _pumpApp(tester, db);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Log'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.byType(SessionDetailScreen), findsOneWidget);
      expect(find.text(kAddSessionTitle), findsOneWidget);
      expect(
        tester
            .widget<NavigationBar>(
              find.byType(NavigationBar, skipOffstage: false),
            )
            .selectedIndex,
        1,
      );

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SessionDetailScreen), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );

      await _unmount(tester);
    });

    testWidgets('the Focus route builds FocusScreen', (tester) async {
      final haptics = _FakeHaptics();
      final wakelock = _FakeWakelock();
      await tester.pumpWidget(
        ProviderScope(
            overrides: [
            activeSessionProvider.overrideWithValue(AsyncData<Session?>(_session())),
            elapsedProvider.overrideWithValue(Duration.zero),
            pausedTotalProvider.overrideWithValue(Duration.zero),
            keepScreenOnProvider.overrideWithValue(true),
            hapticsServiceProvider.overrideWithValue(haptics),
            wakelockServiceProvider.overrideWithValue(wakelock),
            minSessionSecondsProvider.overrideWithValue(60),
            pickerPlansProvider.overrideWithValue(
              AsyncData<List<Plan>>([_plan()]),
            ),
            pickerSubjectsProvider.overrideWithValue(
              AsyncData<List<Subject>>([_subject()]),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: GoRouter(
              initialLocation: AppRoutes.focus,
              routes: [
                GoRoute(
                  path: AppRoutes.focus,
                  builder: (_, __) => const FocusScreen(),
                ),
                GoRoute(
                  path: AppRoutes.today,
                  builder: (_, __) => const Scaffold(
                    body: Center(child: Text('Today')),
                  ),
                ),
              ],
            ),
            theme: lightTheme,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tester.takeException(), isNull);
      expect(find.byType(FocusScreen), findsOneWidget);
    });
  });
}

/// Pumps the real app router with the in-memory database override.
Future<void> _pumpApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
      child: const StudyMatesApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Navigates the app router to [location].
void _go(WidgetTester tester, String location) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(StudyMatesApp)),
  );
  container.read(routerProvider).go(location);
}

/// Unmounts the app so the drift stream is cancelled and its cleanup timer
/// runs before the test framework checks for pending timers.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
}
