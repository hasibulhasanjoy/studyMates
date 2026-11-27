@Timeout(Duration(seconds: 20))
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/onboarding/domain/onboarding_draft.dart';
import 'package:studymates/features/onboarding/domain/onboarding_repository.dart';
import 'package:studymates/features/onboarding/presentation/onboarding_controller.dart';
import 'package:studymates/features/onboarding/presentation/onboarding_screen.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';

class _FakeOnboardingRepository implements OnboardingRepository {
  int completeCalls = 0;
  int skipAllCalls = 0;
  OnboardingDraft? lastDraft;
  Completer<void>? pending;
  Object? error;

  @override
  Future<void> complete(OnboardingDraft draft) async {
    completeCalls++;
    lastDraft = draft;
    final Completer<void>? gate = pending;
    if (gate != null) await gate.future;
    final Object? failure = error;
    if (failure != null) throw failure;
  }

  @override
  Future<void> skipAll() async {
    skipAllCalls++;
  }
}

class _MockPlanRepository extends Mock implements PlanRepository {}

Plan _general() => const Plan(
  id: 'general-id',
  name: 'General',
  color: 0xFF5B5BD6,
  icon: 'book',
  isArchived: false,
  isDefault: true,
  createdAt: 1,
  updatedAt: 1,
);

Future<_FakeOnboardingRepository> _pumpOnboarding(
  WidgetTester tester, {
  ThemeData? theme,
  List<Plan> plans = const <Plan>[],
}) async {
  final _FakeOnboardingRepository repository = _FakeOnboardingRepository();
  final _MockPlanRepository planRepository = _MockPlanRepository();
  when(() => planRepository.listPlans(includeArchived: true))
      .thenAnswer((_) async => plans);

  final GoRouter router = GoRouter(
    initialLocation: AppRoutes.onboarding,
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.today,
        builder: (context, state) =>
            const Scaffold(body: Center(child: Text('TODAY_STUB'))),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        onboardingRepositoryProvider.overrideWithValue(repository),
        planRepositoryProvider.overrideWithValue(planRepository),
      ],
      child: MaterialApp.router(
        theme: theme ?? lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  return repository;
}

Future<void> settleStep(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

Future<void> goToPlanStep(WidgetTester tester) async {
  await tester.tap(find.text('Get started'));
  await settleStep(tester);
}

Future<void> goToDayStartStep(WidgetTester tester) async {
  await goToPlanStep(tester);
  await tester.tap(find.text('Next'));
  await settleStep(tester);
}

void main() {
  testWidgets('shows the welcome step first', (WidgetTester tester) async {
    await _pumpOnboarding(tester);

    expect(find.text('StudyMates'), findsOneWidget);
    expect(find.text('Track your study time, calmly.'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('Get started goes to the plan step', (WidgetTester tester) async {
    await _pumpOnboarding(tester);

    await goToPlanStep(tester);

    expect(find.text('What are you studying?'), findsOneWidget);
    expect(find.text('Plan name'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.bySemanticsLabel('Step 2 of 3'), findsOneWidget);
  });

  testWidgets('Skip on the welcome step goes to Today and calls skipAll', (
    WidgetTester tester,
  ) async {
    final _FakeOnboardingRepository repository = await _pumpOnboarding(tester);

    await tester.tap(find.text('Skip'));
    await settleStep(tester);

    expect(repository.skipAllCalls, 1);
    expect(repository.completeCalls, 0);
    expect(find.text('TODAY_STUB'), findsOneWidget);
  });

  testWidgets('a taken plan name shows the inline error and stays', (
    WidgetTester tester,
  ) async {
    await _pumpOnboarding(tester, plans: <Plan>[_general()]);
    await goToPlanStep(tester);

    await tester.enterText(
      find.byKey(const Key('onboarding_plan_name')),
      'General',
    );
    await tester.tap(find.text('Next'));
    await settleStep(tester);

    expect(find.text('This name already exists.'), findsOneWidget);
    expect(find.text('What are you studying?'), findsOneWidget);
    expect(find.text('TODAY_STUB'), findsNothing);
  });

  testWidgets('a valid plan and subject are saved and Today opens', (
    WidgetTester tester,
  ) async {
    final _FakeOnboardingRepository repository = await _pumpOnboarding(tester);
    await goToPlanStep(tester);

    await tester.enterText(
      find.byKey(const Key('onboarding_plan_name')),
      'BCS',
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('onboarding_subject_name')),
      'English',
    );
    await tester.tap(find.text('Next'));
    await settleStep(tester);
    expect(find.text('When does your day start?'), findsOneWidget);
    expect(find.text('12:00 AM'), findsOneWidget);

    await tester.tap(find.text('Finish'));
    await settleStep(tester);

    expect(repository.completeCalls, 1);
    expect(repository.lastDraft?.planName, 'BCS');
    expect(repository.lastDraft?.subjectName, 'English');
    expect(repository.lastDraft?.dayStartMinutes, 0);
    expect(find.text('TODAY_STUB'), findsOneWidget);
  });

  testWidgets('Skip on the plan step reaches the day-start step', (
    WidgetTester tester,
  ) async {
    await _pumpOnboarding(tester);
    await goToPlanStep(tester);

    await tester.tap(find.text('Skip'));
    await settleStep(tester);

    expect(find.text('When does your day start?'), findsOneWidget);
    expect(find.text('12:00 AM'), findsOneWidget);
  });

  testWidgets('system back walks day start -> plan -> welcome', (
    WidgetTester tester,
  ) async {
    await _pumpOnboarding(tester);
    await goToPlanStep(tester);
    await tester.tap(find.text('Skip'));
    await settleStep(tester);
    expect(find.text('When does your day start?'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settleStep(tester);
    expect(find.text('What are you studying?'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settleStep(tester);
    expect(find.text('StudyMates'), findsOneWidget);
  });

  testWidgets('primary and skip buttons have at least a 48 dp target', (
    WidgetTester tester,
  ) async {
    await _pumpOnboarding(tester);

    final Size primary = tester.getSize(
      find.byKey(const Key('onboarding_primary_button')),
    );
    final Size skip = tester.getSize(
      find.byKey(const Key('onboarding_skip_button')),
    );

    expect(primary.height, greaterThanOrEqualTo(48));
    expect(skip.height, greaterThanOrEqualTo(48));
  });

  testWidgets('Finish tapped twice calls the repository once', (
    WidgetTester tester,
  ) async {
    final _FakeOnboardingRepository repository = await _pumpOnboarding(tester);
    await goToDayStartStep(tester);
    final Completer<void> gate = Completer<void>();
    repository.pending = gate;

    await tester.tap(find.text('Finish'));
    await tester.tap(find.text('Finish'));

    expect(repository.completeCalls, 1);

    gate.complete();
    await settleStep(tester);
    expect(find.text('TODAY_STUB'), findsOneWidget);
  });

  testWidgets('a save error shows the SnackBar and stays on day start', (
    WidgetTester tester,
  ) async {
    final _FakeOnboardingRepository repository = await _pumpOnboarding(tester);
    await goToDayStartStep(tester);
    repository.error = Exception('db down');

    await tester.tap(find.text('Finish'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(OnboardingScreen.saveErrorMessage), findsOneWidget);
    expect(find.text('When does your day start?'), findsOneWidget);
    expect(find.text('TODAY_STUB'), findsNothing);
  });

  testWidgets('renders in the light theme without exceptions', (
    WidgetTester tester,
  ) async {
    await _pumpOnboarding(tester, theme: lightTheme);
    expect(tester.takeException(), isNull);
    expect(find.text('StudyMates'), findsOneWidget);
  });

  testWidgets('renders in the dark theme without exceptions', (
    WidgetTester tester,
  ) async {
    await _pumpOnboarding(tester, theme: darkTheme);
    expect(tester.takeException(), isNull);
    expect(find.text('StudyMates'), findsOneWidget);
  });
}
