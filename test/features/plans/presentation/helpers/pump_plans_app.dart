import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/router/app_router.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/domain/subject_repository.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/main.dart';

import '../../../../core/db/db_test_utils.dart';
import '../../../../support/onboarding_test_support.dart';

/// T-10 step 3: the shared widget-test harness for the plan and subject
/// screens.
///
/// Pumps the real app (real theme, real router) against an in-memory
/// [AppDatabase] with the default plan seeded, and exposes the database and
/// its [ProviderContainer] so a test can seed data through the repositories.
class PlansAppHarness {
  PlansAppHarness._(this.db, this.container);

  /// The in-memory database backing the running app.
  final AppDatabase db;

  /// The app's provider container; use it to seed data or read providers.
  final ProviderContainer container;

  PlanRepository get planRepository => container.read(planRepositoryProvider);

  SubjectRepository get subjectRepository =>
      container.read(subjectRepositoryProvider);

  /// The seeded default plan ("General").
  Future<Plan> generalPlan() async {
    final plans = await planRepository.listPlans();
    return plans.firstWhere((plan) => plan.isDefault);
  }

  /// Creates a plan through the repository, exactly like the UI would.
  Future<Plan> createPlan(String name) => planRepository.createPlan(name: name);

  /// Creates a subject inside [planId] through the repository.
  Future<Subject> createSubject({
    required String planId,
    required String name,
    int? color,
  }) =>
      subjectRepository.createSubject(planId: planId, name: name, color: color);

  /// Starts the app's router at [route] and settles.
  ///
  /// The route is a full path (build it with the `AppRoutes` helpers), so a
  /// test never has to walk the UI to reach a screen.
  Future<void> pumpAt(WidgetTester tester, String route) async {
    container.read(routerProvider).go(route);
    await tester.pumpAndSettle();
  }
}

/// Builds an in-memory database with the default plan seeded and pumps the real
/// app on top of it.
///
/// The database is closed in [addTearDown]. When [route] is given, the router
/// is moved to it before the helper returns.
///
/// Drift schedules a zero-duration cleanup timer when a query stream is
/// disposed, and the framework checks for pending timers *before* teardown
/// callbacks run. Closing the database in [addTearDown] alone is therefore not
/// enough: **every test must call [unmountPlansApp] before it ends**. Drift work
/// that must run outside a pump (for example a large query) can be wrapped in
/// [WidgetTester.runAsync].
Future<PlansAppHarness> pumpPlansApp(
  WidgetTester tester, {
  String? route,
  List<Override> overrides = const <Override>[],
}) async {
  final db = openMemoryDb();
  // Force the lazy open so the seed migration creates the default plan.
  await db.select(db.plans).get();
  await markOnboardingDone(db);
  addTearDown(db.close);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(db), ...overrides],
      child: const StudyMatesApp(),
    ),
  );
  await tester.pumpAndSettle();

  final container = ProviderScope.containerOf(
    tester.element(find.byType(StudyMatesApp)),
  );
  final harness = PlansAppHarness._(db, container);

  if (route != null) {
    await harness.pumpAt(tester, route);
  }
  return harness;
}

/// Unmounts the app so drift streams cancel and their cleanup timers run before
/// the test framework checks for pending timers. Call at the end of a test when
/// the widget tree stays mounted.
Future<void> unmountPlansApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(const Duration(milliseconds: 1));
}