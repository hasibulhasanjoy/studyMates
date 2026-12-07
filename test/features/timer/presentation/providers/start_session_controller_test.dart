import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:studymate/features/plans/domain/plan.dart';
import 'package:studymate/features/plans/domain/subject.dart';
import 'package:studymate/features/plans/domain/repository_exception.dart';
import 'package:studymate/features/timer/data/timer_providers.dart';
import 'package:studymate/features/timer/domain/session.dart';
import 'package:studymate/features/timer/domain/timer_repository.dart';
import 'package:studymate/features/timer/domain/validation_error.dart';
import 'package:studymate/features/timer/presentation/providers/start_selection_provider.dart';
import 'package:studymate/features/timer/presentation/providers/start_session_controller.dart';

class _MockTimerRepository extends Mock implements TimerRepository {}

ProviderContainer containerWithTarget({
  required TimerRepository repo,
  required StartTarget? target,
}) {
  return ProviderContainer(
    overrides: [
      timerRepositoryProvider.overrideWithValue(repo),
      startTargetProvider.overrideWithValue(target),
    ],
  );
}

Session _fakeSession({required String planId, String? subjectId}) {
  return Session(
    id: 'session1',
    planId: planId,
    subjectId: subjectId,
    startedAt: 1000,
    endedAt: null,
    status: SessionStatus.running,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: 0,
    updatedAt: 0,
    segments: const [],
  );
}

Plan _plan() => Plan(
  id: 'p1',
  name: 'BCS',
  color: 0xFF5B5BD6,
  icon: 'book',
  isArchived: false,
  isDefault: false,
  createdAt: 0,
  updatedAt: 0,
);

void main() {
  group('startSessionControllerProvider', () {
    late _MockTimerRepository repo;

    setUp(() {
      repo = _MockTimerRepository();
    });

    Future<StartResult> start(StartTarget? target) async {
      final container = containerWithTarget(repo: repo, target: target);
      return container.read(startSessionControllerProvider).start();
    }

    test('success passes the right ids (with subject)', () async {
      final plan = Plan(
        id: 'p1',
        name: 'BCS',
        color: 0xFF5B5BD6,
        icon: 'book',
        isArchived: false,
        isDefault: false,
        createdAt: 0,
        updatedAt: 0,
      );
      final subject = Subject(
        id: 's1',
        planId: 'p1',
        name: 'English',
        color: null,
        isArchived: false,
        createdAt: 0,
        updatedAt: 0,
      );

      when(() => repo.start(planId: 'p1', subjectId: 's1'))
          .thenAnswer((_) async => _fakeSession(planId: 'p1', subjectId: 's1'));

      final result = await start(StartTarget(plan: plan, subject: subject));

      expect(result, isA<Started>());
      verify(() => repo.start(planId: 'p1', subjectId: 's1')).called(1);
    });

    test('success passes plan id only (no subject)', () async {
      final plan = Plan(
        id: 'p1',
        name: 'BCS',
        color: 0xFF5B5BD6,
        icon: 'book',
        isArchived: false,
        isDefault: false,
        createdAt: 0,
        updatedAt: 0,
      );

      when(() => repo.start(planId: 'p1', subjectId: null))
          .thenAnswer((_) async => _fakeSession(planId: 'p1', subjectId: null));

      final result = await start(StartTarget(plan: plan, subject: null));

      expect(result, isA<Started>());
      verify(() => repo.start(planId: 'p1', subjectId: null)).called(1);
    });

    test('no target -> Rejected without calling repository', () async {
      final result = await start(null);

      expect(result, isA<Rejected>());
      final rejected = result as Rejected;
      expect(rejected.message, 'Couldn\'t start the session. Try again.');
      verifyNever(
        () => repo.start(
          planId: any(named: 'planId'),
          subjectId: any(named: 'subjectId'),
        ),
      );
    });

    test('E_ACTIVE_EXISTS -> Rejected with exact §15 message', () async {
      final plan = Plan(
        id: 'p1',
        name: 'BCS',
        color: 0xFF5B5BD6,
        icon: 'book',
        isArchived: false,
        isDefault: false,
        createdAt: 0,
        updatedAt: 0,
      );

      when(() => repo.start(planId: 'p1', subjectId: null))
          .thenAnswer((_) async {
            throw RepositoryException(
              ValidationCode.eActiveExists,
              'Finish or discard your current session first.',
            );
          });

      final result = await start(StartTarget(plan: plan, subject: null));

      expect(result, isA<Rejected>());
      final rejected = result as Rejected;
      expect(rejected.code, 'E_ACTIVE_EXISTS');
      expect(rejected.message, 'Finish or discard your current session first.');
    });

    test('E_NOT_FOUND -> Rejected with specific copy', () async {
      final plan = _plan();
      when(() => repo.start(planId: 'p1', subjectId: null)).thenAnswer((
        _,
      ) async {
        throw RepositoryException(ValidationCode.eNotFound, 'Plan not found.');
      });

      final result = await start(StartTarget(plan: plan, subject: null));

      expect(result, isA<Rejected>());
      final rejected = result as Rejected;
      expect(rejected.code, 'E_NOT_FOUND');
      expect(
        rejected.message,
        'The selected plan or subject no longer exists.',
      );
    });

    test('E_OVERLAP -> Rejected with specific copy, no placeholders', () async {
      final plan = _plan();
      when(() => repo.start(planId: 'p1', subjectId: null))
          .thenAnswer((_) async {
            throw RepositoryException(
              ValidationCode.eOverlap,
              ValidationCode.eOverlap.template,
            );
          });

      final result = await start(StartTarget(plan: plan, subject: null));

      expect(result, isA<Rejected>());
      final rejected = result as Rejected;
      expect(rejected.code, 'E_OVERLAP');
      expect(rejected.message, 'This time conflicts with another session.');
      expect(rejected.message, isNot(contains('{')));
    });

    test('E_SUBJECT_PLAN_MISMATCH -> Rejected with §15 copy', () async {
      final plan = _plan();
      when(() => repo.start(planId: 'p1', subjectId: null))
          .thenAnswer((_) async {
            throw RepositoryException(
              ValidationCode.eSubjectPlanMismatch,
              'ignored',
            );
          });

      final result = await start(StartTarget(plan: plan, subject: null));

      expect(result, isA<Rejected>());
      final rejected = result as Rejected;
      expect(rejected.code, 'E_SUBJECT_PLAN_MISMATCH');
      expect(
        rejected.message,
        'This subject does not belong to the selected plan.',
      );
    });

    test('E_PLAN_ARCHIVED -> Rejected with specific copy', () async {
      final plan = _plan();
      when(() => repo.start(planId: 'p1', subjectId: null))
          .thenAnswer((_) async {
            throw RepositoryException(
              ValidationCode.ePlanArchived,
              ValidationCode.ePlanArchived.template,
            );
          });

      final result = await start(StartTarget(plan: plan, subject: null));

      expect(result, isA<Rejected>());
      final rejected = result as Rejected;
      expect(rejected.code, 'E_PLAN_ARCHIVED');
      expect(rejected.message, 'This plan is archived. Unarchive it first.');
    });

    test('E_SUBJECT_ARCHIVED -> Rejected with specific copy', () async {
      final plan = _plan();
      when(() => repo.start(planId: 'p1', subjectId: null))
          .thenAnswer((_) async {
            throw RepositoryException(
              ValidationCode.eSubjectArchived,
              ValidationCode.eSubjectArchived.template,
            );
          });

      final result = await start(StartTarget(plan: plan, subject: null));

      expect(result, isA<Rejected>());
      final rejected = result as Rejected;
      expect(rejected.code, 'E_SUBJECT_ARCHIVED');
      expect(rejected.message, 'This subject is archived. Unarchive it first.');
    });

    test('unknown error -> generic message (D11)', () async {
      final plan = Plan(
        id: 'p1',
        name: 'BCS',
        color: 0xFF5B5BD6,
        icon: 'book',
        isArchived: false,
        isDefault: false,
        createdAt: 0,
        updatedAt: 0,
      );

      when(() => repo.start(planId: 'p1', subjectId: null))
          .thenAnswer((_) async {
            throw Exception('boom');
          });

      final result = await start(StartTarget(plan: plan, subject: null));

      expect(result, isA<Rejected>());
      final rejected = result as Rejected;
      expect(rejected.message, 'Couldn\'t start the session. Try again.');
    });

    test(
      'two rapid calls -> repository called once (double-tap guard)',
      () async {
        final plan = Plan(
          id: 'p1',
          name: 'BCS',
          color: 0xFF5B5BD6,
          icon: 'book',
          isArchived: false,
          isDefault: false,
          createdAt: 0,
          updatedAt: 0,
        );

        when(
          () => repo.start(planId: 'p1', subjectId: null),
        ).thenAnswer((_) async => _fakeSession(planId: 'p1', subjectId: null));

        final container = containerWithTarget(
          repo: repo,
          target: StartTarget(plan: plan, subject: null),
        );
        final controller = container.read(startSessionControllerProvider);

        final future1 = controller.start();
        final future2 = controller.start();

        await future1;
        await future2;

        verify(() => repo.start(planId: 'p1', subjectId: null)).called(1);
      },
    );

    test('in-progress flag resets after failure', () async {
      final plan = Plan(
        id: 'p1',
        name: 'BCS',
        color: 0xFF5B5BD6,
        icon: 'book',
        isArchived: false,
        isDefault: false,
        createdAt: 0,
        updatedAt: 0,
      );

      when(() => repo.start(planId: 'p1', subjectId: null))
          .thenAnswer((_) async {
            throw RepositoryException(
              ValidationCode.eActiveExists,
              'Finish or discard your current session first.',
            );
          });

      final container = containerWithTarget(
        repo: repo,
        target: StartTarget(plan: plan, subject: null),
      );
      final controller = container.read(startSessionControllerProvider);

      expect(controller.isInProgress, isFalse);
      await controller.start();
      expect(controller.isInProgress, isFalse);
    });
  });
}
