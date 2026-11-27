@Timeout(Duration(seconds: 20))
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/features/onboarding/domain/onboarding_draft.dart';
import 'package:studymates/features/onboarding/domain/onboarding_repository.dart';
import 'package:studymates/features/onboarding/presentation/onboarding_controller.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';

class _MockOnboardingRepository extends Mock implements OnboardingRepository {}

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

void main() {
  late _MockOnboardingRepository onboardingRepository;
  late _MockPlanRepository planRepository;
  late ProviderContainer container;
  late OnboardingController controller;

  setUp(() {
    registerFallbackValue(const OnboardingDraft());
    onboardingRepository = _MockOnboardingRepository();
    planRepository = _MockPlanRepository();
    when(() => planRepository.listPlans(includeArchived: true))
        .thenAnswer((_) async => <Plan>[]);
    when(() => onboardingRepository.complete(any())).thenAnswer((_) async {});
    when(() => onboardingRepository.skipAll()).thenAnswer((_) async {});

    container = ProviderContainer(
      overrides: [
        onboardingRepositoryProvider.overrideWithValue(onboardingRepository),
        planRepositoryProvider.overrideWithValue(planRepository),
      ],
    );
    addTearDown(container.dispose);
    controller = container.read(onboardingControllerProvider.notifier);
  });

  int step() => container.read(onboardingControllerProvider).step;
  OnboardingFlowState state() => container.read(onboardingControllerProvider);

  Future<void> advanceToPlanStep() => controller.next();
  Future<void> advanceToDayStartStep() async {
    await advanceToPlanStep();
    await controller.next();
  }

  test('starts at step 0', () {
    expect(step(), 0);
    expect(state().draft, const OnboardingDraft());
    expect(state().isSaving, isFalse);
  });

  test('next and back clamp at the ends', () async {
    controller.back();
    expect(step(), 0);

    await controller.next();
    expect(step(), 1);
    await controller.next();
    expect(step(), 2);
    await controller.next();
    expect(step(), 2);

    controller.back();
    expect(step(), 1);
    controller.back();
    expect(step(), 0);
    controller.back();
    expect(step(), 0);
  });

  test('skip on step 0 calls skipAll once and returns done', () async {
    final OnboardingOutcome outcome = await controller.skip();

    expect(outcome, OnboardingOutcome.done);
    verify(() => onboardingRepository.skipAll()).called(1);
    verifyNever(() => onboardingRepository.complete(any()));
  });

  test('skip on step 1 clears the plan draft and goes to step 2', () async {
    await advanceToPlanStep();
    controller.setPlanName('BCS');
    controller.setSubjectName('English');
    controller.setDayStart(240);

    final OnboardingOutcome outcome = await controller.skip();

    expect(outcome, OnboardingOutcome.continueFlow);
    expect(step(), 2);
    expect(state().draft.planName, '');
    expect(state().draft.subjectName, '');
    expect(state().draft.planColorArgb, kOnboardingDefaultPlanColorArgb);
    expect(state().draft.dayStartMinutes, 240);
    verifyNever(() => onboardingRepository.complete(any()));
    verifyNever(() => onboardingRepository.skipAll());
  });

  test('skip on step 2 commits the valid draft', () async {
    await advanceToPlanStep();
    controller.setPlanName('BCS');
    controller.setSubjectName('English');
    controller.setDayStart(240);
    await controller.next();
    expect(step(), 2);

    final OnboardingOutcome outcome = await controller.skip();

    expect(outcome, OnboardingOutcome.done);
    final OnboardingDraft committed =
        verify(() => onboardingRepository.complete(captureAny()))
                .captured
                .single
            as OnboardingDraft;
    expect(committed.planName, 'BCS');
    expect(committed.subjectName, 'English');
    expect(committed.dayStartMinutes, 240);
  });

  test('step 1 next with both fields empty advances without error', () async {
    await advanceToPlanStep();

    await controller.next();

    expect(step(), 2);
    expect(state().planNameError, isNull);
    expect(state().subjectNameError, isNull);
  });

  test(
    'empty plan with a subject advances and the subject is ignored',
    () async {
      await advanceToPlanStep();
      controller.setSubjectName('English');

      await controller.next();

      expect(step(), 2);
      expect(state().planNameError, isNull);
      expect(state().draft.normalized().hasSubject, isFalse);
    },
  );

  test('a taken plan name sets the error and does not advance', () async {
    when(() => planRepository.listPlans(includeArchived: true))
        .thenAnswer((_) async => <Plan>[_general()]);
    await advanceToPlanStep();
    controller.setPlanName('general');

    await controller.next();

    expect(step(), 1);
    expect(state().planNameError, 'This name already exists.');
  });

  test('editing the name clears the error', () async {
    when(() => planRepository.listPlans(includeArchived: true))
        .thenAnswer((_) async => <Plan>[_general()]);
    await advanceToPlanStep();
    controller.setPlanName('general');
    await controller.next();
    expect(state().planNameError, isNotNull);

    controller.setPlanName('GK');

    expect(state().planNameError, isNull);
  });

  test('a 41-character plan name sets E_NAME_EMPTY without a query', () async {
    await advanceToPlanStep();
    controller.setPlanName('a' * 41);

    await controller.next();

    expect(step(), 1);
    expect(state().planNameError, 'Enter a name of 1 to 40 characters.');
  });

  test(
    'finish calls complete exactly once when invoked twice quickly',
    () async {
      await advanceToDayStartStep();
      final Completer<void> pending = Completer<void>();
      when(() => onboardingRepository.complete(any()))
          .thenAnswer((_) => pending.future);

      final Future<OnboardingOutcome> first = controller.finish();
      final Future<OnboardingOutcome> second = controller.finish();

      expect(await second, OnboardingOutcome.busy);
      pending.complete();
      expect(await first, OnboardingOutcome.done);
      verify(() => onboardingRepository.complete(any())).called(1);
    },
  );

  test('a repository failure sets saveFailed and stays on step 2', () async {
    await advanceToDayStartStep();
    when(() => onboardingRepository.complete(any()))
        .thenAnswer((_) async => throw Exception('db down'));

    final OnboardingOutcome outcome = await controller.finish();

    expect(outcome, OnboardingOutcome.failed);
    expect(state().saveFailed, isTrue);
    expect(state().isSaving, isFalse);
    expect(step(), 2);
  });

  test('a successful finish returns done', () async {
    await advanceToDayStartStep();

    final OnboardingOutcome outcome = await controller.finish();

    expect(outcome, OnboardingOutcome.done);
    expect(state().saveFailed, isFalse);
    expect(state().isSaving, isFalse);
    verify(() => onboardingRepository.complete(any())).called(1);
  });
}
