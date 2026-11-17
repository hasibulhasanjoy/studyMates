import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/router/app_router.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/features/plans/data/drift_plan_repository.dart';
import 'package:studymates/features/plans/presentation/plan_detail_screen.dart';
import 'package:studymates/features/plans/presentation/subject_detail_screen.dart';
import 'package:studymates/main.dart';

import 'db/db_test_utils.dart';

/// T-10 step 2: the id-keyed detail routes and their path helpers.
void main() {
  group('T-10 step 2: plan detail routes', () {
    late AppDatabase db;

    setUp(() async {
      db = openMemoryDb();
      // Let the seed migration create the default plan ("General").
      await db.select(db.plans).get();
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
