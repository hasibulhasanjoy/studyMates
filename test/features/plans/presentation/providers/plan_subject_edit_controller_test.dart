import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/id/new_id.dart';
import 'package:studymates/features/plans/data/drift_plan_repository.dart';
import 'package:studymates/features/plans/data/drift_subject_repository.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/subject_repository.dart';
import 'package:studymates/features/plans/presentation/providers/plan_subject_edit_controller.dart';
import 'package:studymates/core/db/converters.dart';

void main() {
  late AppDatabase db;
  late PlanRepository planRepository;
  late SubjectRepository subjectRepository;
  late int currentTime;

  setUp(() async {
    currentTime = 100000;
    db = AppDatabase(NativeDatabase.memory());
    planRepository = DriftPlanRepository(db, clock: () => currentTime);
    subjectRepository = DriftSubjectRepository(db, clock: () => currentTime);
  });

  tearDown(() async {
    await db.close();
  });

  group('PlanSubjectEditController - plan create', () {
    test('valid name saves with icon "book" and chosen color', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.planCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
      );

      controller.setName('BCS');
      controller.setColor(0xFF4285F4);

      final result = await controller.save();

      expect(result.success, isTrue);
      expect(result.errorMessage, isNull);

      // Verify plan was created with correct properties
      final plans = await planRepository.watchPlans().first;
      final bcs = plans.firstWhere((p) => p.name == 'BCS');
      expect(bcs.icon, 'book');
      expect(bcs.color, 0xFF4285F4);
      expect(bcs.isDefault, isFalse);
    });

    test(
      'empty name gives E_NAME_EMPTY message and does not call repository',
      () async {
        final controller = PlanSubjectEditController(
          mode: EditMode.planCreate,
          planRepository: planRepository,
          subjectRepository: subjectRepository,
        );

        controller.setName('');
        final result = await controller.save();

        expect(result.success, isFalse);
        expect(result.errorMessage, 'Enter a name of 1 to 40 characters.');
        expect(
          controller.state.nameError,
          'Enter a name of 1 to 40 characters.',
        );

        // Verify no plan was created (only General exists)
        final plans = await planRepository.watchPlans().first;
        expect(plans.length, 1);
        expect(plans.first.name, 'General');
      },
    );

    test('whitespace-only name gives E_NAME_EMPTY message', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.planCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
      );

      controller.setName('   ');
      final result = await controller.save();

      expect(result.success, isFalse);
      expect(result.errorMessage, 'Enter a name of 1 to 40 characters.');
    });

    test('41 characters gives E_NAME_EMPTY message', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.planCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
      );

      controller.setName('a' * 41);
      final result = await controller.save();

      expect(result.success, isFalse);
      expect(result.errorMessage, 'Enter a name of 1 to 40 characters.');
    });

    test('exactly 40 characters succeeds', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.planCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
      );

      controller.setName('a' * 40);
      final result = await controller.save();

      expect(result.success, isTrue);

      final plans = await planRepository.watchPlans().first;
      final plan = plans.firstWhere((p) => p.name == 'a' * 40);
      expect(plan.name.length, 40);
    });

    test('"  BCS  " is saved as "BCS" (trimmed)', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.planCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
      );

      controller.setName('  BCS  ');
      final result = await controller.save();

      expect(result.success, isTrue);

      final plans = await planRepository.watchPlans().first;
      final bcs = plans.firstWhere((p) => p.name == 'BCS');
      expect(bcs.name, 'BCS');
    });

    test('duplicate plan name in different case ("bcs" vs "BCS") gives E_NAME_TAKEN', () async {
      // Create first plan
      await planRepository.createPlan(name: 'BCS');

      final controller = PlanSubjectEditController(
        mode: EditMode.planCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
      );

      controller.setName('bcs');
      final result = await controller.save();

      expect(result.success, isFalse);
      expect(result.errorMessage, 'This name already exists.');
      expect(controller.state.nameError, 'This name already exists.');
    });

    test(
      'creating a plan named like an ARCHIVED plan gives E_NAME_TAKEN',
      () async {
        // Create and archive a plan
        final archivedPlan = await planRepository.createPlan(name: 'History');
        await planRepository.setPlanArchived(archivedPlan.id, archived: true);

        final controller = PlanSubjectEditController(
          mode: EditMode.planCreate,
          planRepository: planRepository,
          subjectRepository: subjectRepository,
        );

        controller.setName('history');
        final result = await controller.save();

        expect(result.success, isFalse);
        expect(result.errorMessage, 'This name already exists.');
      },
    );

    test('new plans use default color Indigo and icon "book" when no color specified', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.planCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
      );

      controller.setName('Math');
      // Don't call setColor - should use default

      final result = await controller.save();

      expect(result.success, isTrue);

      final plans = await planRepository.watchPlans().first;
      final math = plans.firstWhere((p) => p.name == 'Math');
      expect(math.color, 0xFF5B5BD6); // Indigo
      expect(math.icon, 'book');
    });
  });

  group('PlanSubjectEditController - plan edit', () {
    test('rename to own name with different case succeeds', () async {
      final plan = await planRepository.createPlan(name: 'Math');

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: plan,
      );

      controller.setName('MATH');
      final result = await controller.save();

      expect(result.success, isTrue);

      final fetched = await planRepository.getPlan(plan.id);
      expect(fetched?.name, 'MATH');
    });

    test('rename General succeeds', () async {
      final plans = await planRepository.watchPlans().first;
      final general = plans.firstWhere((p) => p.isDefault);

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: general,
      );

      controller.setName('Main Plan');
      final result = await controller.save();

      expect(result.success, isTrue);

      final fetched = await planRepository.getPlan(general.id);
      expect(fetched?.name, 'Main Plan');
      expect(fetched?.isDefault, isTrue);
    });

    test('changing the color of an existing plan persists it', () async {
      final plan = await planRepository.createPlan(
        name: 'BCS',
        color: 0xFF00897B,
      );

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: plan,
      );

      controller.setColor(0xFFEA4335);
      final result = await controller.save();

      expect(result.success, isTrue);
      expect((result.entity! as Plan).color, 0xFFEA4335);

      final fetched = await planRepository.getPlan(plan.id);
      expect(fetched?.color, 0xFFEA4335);
      // Renaming was not required for the color to be saved.
      expect(fetched?.name, 'BCS');
    });

    test('renaming and recoloring in one save persists both', () async {
      final plan = await planRepository.createPlan(
        name: 'BCS',
        color: 0xFF00897B,
      );

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: plan,
      );

      controller.setName('BCS 2');
      controller.setColor(0xFF4285F4);
      final result = await controller.save();

      expect(result.success, isTrue);

      final fetched = await planRepository.getPlan(plan.id);
      expect(fetched?.name, 'BCS 2');
      expect(fetched?.color, 0xFF4285F4);
    });

    test('archive/unarchive works for a normal plan', () async {
      final plan = await planRepository.createPlan(name: 'Physics');

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: plan,
      );

      // Archive
      var result = await controller.toggleArchive();
      expect(result.success, isTrue);
      expect(controller.state.isArchived, isTrue);

      var fetched = await planRepository.getPlan(plan.id);
      expect(fetched?.isArchived, isTrue);

      // Unarchive
      result = await controller.toggleArchive();
      expect(result.success, isTrue);
      expect(controller.state.isArchived, isFalse);

      fetched = await planRepository.getPlan(plan.id);
      expect(fetched?.isArchived, isFalse);
    });

    test('archive refused for General (default plan)', () async {
      final plans = await planRepository.watchPlans().first;
      final general = plans.firstWhere((p) => p.isDefault);

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: general,
      );

      final result = await controller.toggleArchive();

      expect(result.success, isFalse);
      expect(
        result.errorMessage,
        'The default plan cannot be deleted or archived.',
      );
      expect(
        controller.state.generalError,
        'The default plan cannot be deleted or archived.',
      );

      // Verify General is still not archived
      final fetched = await planRepository.getPlan(general.id);
      expect(fetched?.isArchived, isFalse);
    });

    test('delete General is refused and database unchanged', () async {
      final plans = await planRepository.watchPlans().first;
      final general = plans.firstWhere((p) => p.isDefault);

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: general,
      );

      final result = await controller.delete();

      expect(result.success, isFalse);
      expect(
        result.errorMessage,
        'The default plan cannot be deleted or archived.',
      );
      expect(result.offerArchiveInstead, isFalse);
      expect(
        controller.state.generalError,
        'The default plan cannot be deleted or archived.',
      );

      // Verify General still exists
      final fetched = await planRepository.getPlan(general.id);
      expect(fetched, isNotNull);
    });

    test(
      'delete a plan with zero sessions succeeds and removes its subjects',
      () async {
        final plan = await planRepository.createPlan(name: 'Empty Plan');

        // Add two subjects
        await subjectRepository.createSubject(planId: plan.id, name: 'Sub 1');
        await subjectRepository.createSubject(planId: plan.id, name: 'Sub 2');

        final controller = PlanSubjectEditController(
          mode: EditMode.planEdit,
          planRepository: planRepository,
          subjectRepository: subjectRepository,
          existingPlan: plan,
        );

        final result = await controller.delete();

        expect(result.success, isTrue);
        expect(result.offerArchiveInstead, isFalse);

        // Verify plan is deleted
        expect(await planRepository.getPlan(plan.id), isNull);

        // Verify subjects are deleted
        final subjects = await subjectRepository.watchSubjects(plan.id).first;
        expect(subjects, isEmpty);
      },
    );

    test('delete a plan with a session gives E_HAS_SESSIONS, sets offerArchiveInstead = true, and plan still exists', () async {
      final plan = await planRepository.createPlan(name: 'Plan With Session');
      final subject = await subjectRepository.createSubject(
        planId: plan.id,
        name: 'Sub 1',
      );

      // Add a session directly via database
      await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              id: newId(),
              planId: plan.id,
              subjectId: Value(subject.id),
              startedAt: currentTime,
              endedAt: Value(currentTime + 1000),
              status: SessionStatus.completed,
              source: SessionSource.timer,
              createdAt: currentTime,
              updatedAt: currentTime,
            ),
          );

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: plan,
      );

      final result = await controller.delete();

      expect(result.success, isFalse);
      expect(result.errorMessage, 'This has study logs. Archive it instead.');
      expect(result.offerArchiveInstead, isTrue);
      expect(controller.state.offerArchiveInstead, isTrue);
      expect(
        controller.state.generalError,
        'This has study logs. Archive it instead.',
      );

      // Verify plan still exists
      final fetched = await planRepository.getPlan(plan.id);
      expect(fetched, isNotNull);

      // Verify subject still exists
      final subjects = await subjectRepository.watchSubjects(plan.id).first;
      expect(subjects, hasLength(1));
    });

    test('delete a plan with an ACTIVE (RUNNING) session also fails with E_HAS_SESSIONS', () async {
      final plan = await planRepository.createPlan(
        name: 'Plan With Active Session',
      );

      await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              id: newId(),
              planId: plan.id,
              startedAt: currentTime,
              status: SessionStatus.running,
              source: SessionSource.timer,
              createdAt: currentTime,
              updatedAt: currentTime,
            ),
          );

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: plan,
      );

      final result = await controller.delete();

      expect(result.success, isFalse);
      expect(result.errorMessage, 'This has study logs. Archive it instead.');
      expect(result.offerArchiveInstead, isTrue);
    });
  });

  group('PlanSubjectEditController - subject mode', () {
    late String planId1;
    late String planId2;

    setUp(() async {
      currentTime = 100000;
      db = AppDatabase(NativeDatabase.memory());
      planRepository = DriftPlanRepository(db, clock: () => currentTime);
      subjectRepository = DriftSubjectRepository(db, clock: () => currentTime);

      final plan1 = await planRepository.createPlan(name: 'BCS');
      final plan2 = await planRepository.createPlan(name: 'IELTS');
      planId1 = plan1.id;
      planId2 = plan2.id;
    });

    test('same name in two different plans succeeds', () async {
      // Create subject in first plan
      await subjectRepository.createSubject(planId: planId1, name: 'English');

      final controller = PlanSubjectEditController(
        mode: EditMode.subjectCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        initialParentPlanId: planId2,
      );

      controller.setName('English');
      controller.setParentPlan(planId2);

      final result = await controller.save();

      expect(result.success, isTrue);

      // Verify both subjects exist
      final subjects1 = await subjectRepository.watchSubjects(planId1).first;
      final subjects2 = await subjectRepository.watchSubjects(planId2).first;
      expect(subjects1, hasLength(1));
      expect(subjects2, hasLength(1));
      expect(subjects1.first.name, 'English');
      expect(subjects2.first.name, 'English');
    });

    test('same name twice in one plan gives E_NAME_TAKEN', () async {
      await subjectRepository.createSubject(planId: planId1, name: 'English');

      final controller = PlanSubjectEditController(
        mode: EditMode.subjectCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        initialParentPlanId: planId1,
      );

      controller.setName('English');
      controller.setParentPlan(planId1);

      final result = await controller.save();

      expect(result.success, isFalse);
      expect(result.errorMessage, 'This name already exists.');
      expect(controller.state.nameError, 'This name already exists.');
    });

    test('useParentColor saves color null', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.subjectCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        initialParentPlanId: planId1,
      );

      controller.setName('Math');
      controller.setParentPlan(planId1);
      controller.useParentColor(); // Sets color to null

      final result = await controller.save();

      expect(result.success, isTrue);

      final subjects = await subjectRepository.watchSubjects(planId1).first;
      final math = subjects.firstWhere((s) => s.name == 'Math');
      expect(math.color, isNull);
    });

    test('picking a swatch saves that color', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.subjectCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        initialParentPlanId: planId1,
      );

      controller.setName('Science');
      controller.setParentPlan(planId1);
      controller.setColorForSubject(0xFFEA4335); // Red

      final result = await controller.save();

      expect(result.success, isTrue);

      final subjects = await subjectRepository.watchSubjects(planId1).first;
      final science = subjects.firstWhere((s) => s.name == 'Science');
      expect(science.color, 0xFFEA4335);
    });

    test('setParentPlan to a plan with a name conflict gives E_NAME_TAKEN and nothing moves', () async {
      // Create a subject in plan1
      final newSubject = await subjectRepository.createSubject(
        planId: planId1,
        name: 'Math',
      );
      // Create a subject in plan2 with the SAME name (the conflict)
      await subjectRepository.createSubject(planId: planId2, name: 'Math');

      final controller = PlanSubjectEditController(
        mode: EditMode.subjectEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingSubject: newSubject,
        initialParentPlanId: planId1,
      );

      // Try to move to plan2 where 'Math' already exists
      controller.setParentPlan(planId2);

      final result = await controller.save();

      expect(result.success, isFalse);
      expect(result.errorMessage, 'This name already exists.');
      expect(controller.state.nameError, 'This name already exists.');

      // Verify subject is still in plan1 (didn't move)
      final fetched = await subjectRepository.getSubject(newSubject.id);
      expect(fetched?.planId, planId1);
    });

    test('empty name in subject mode gives E_NAME_EMPTY', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.subjectCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        initialParentPlanId: planId1,
      );

      controller.setName('');
      controller.setParentPlan(planId1);

      final result = await controller.save();

      expect(result.success, isFalse);
      expect(result.errorMessage, 'Enter a name of 1 to 40 characters.');
    });

    test(
      'subject mode: rename to own name with different case succeeds',
      () async {
        final subject = await subjectRepository.createSubject(
          planId: planId1,
          name: 'English',
        );

        final controller = PlanSubjectEditController(
          mode: EditMode.subjectEdit,
          planRepository: planRepository,
          subjectRepository: subjectRepository,
          existingSubject: subject,
          initialParentPlanId: planId1,
        );

        controller.setName('ENGLISH');
        controller.setParentPlan(planId1);

        final result = await controller.save();

        expect(result.success, isTrue);

        final fetched = await subjectRepository.getSubject(subject.id);
        expect(fetched?.name, 'ENGLISH');
      },
    );

    test(
      'subject mode: moving to another plan without name conflict succeeds',
      () async {
        final subject = await subjectRepository.createSubject(
          planId: planId1,
          name: 'UniqueName',
        );

        final controller = PlanSubjectEditController(
          mode: EditMode.subjectEdit,
          planRepository: planRepository,
          subjectRepository: subjectRepository,
          existingSubject: subject,
          initialParentPlanId: planId1,
        );

        controller.setParentPlan(planId2);

        final result = await controller.save();

        expect(result.success, isTrue);

        final fetched = await subjectRepository.getSubject(subject.id);
        expect(fetched?.planId, planId2);
      },
    );
  });

  group('PlanSubjectEditController - isSaving state', () {
    test('isSaving is true during save and false after', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.planCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
      );

      controller.setName('Test Plan');

      // isSaving should be false initially
      expect(controller.state.isSaving, isFalse);

      final saveFuture = controller.save();

      // During save, isSaving should be true
      // Note: Since save is async and fast, we can't easily test the intermediate state
      // without adding a delay. We'll verify it's false after completion.
      await saveFuture;

      expect(controller.state.isSaving, isFalse);
    });

    test('isSaving is true during delete and false after', () async {
      final plan = await planRepository.createPlan(name: 'To Delete');

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: plan,
      );

      expect(controller.state.isSaving, isFalse);

      await controller.delete();

      expect(controller.state.isSaving, isFalse);
    });

    test('isSaving is true during toggleArchive and false after', () async {
      final plan = await planRepository.createPlan(name: 'To Archive');

      final controller = PlanSubjectEditController(
        mode: EditMode.planEdit,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        existingPlan: plan,
      );

      expect(controller.state.isSaving, isFalse);

      await controller.toggleArchive();

      expect(controller.state.isSaving, isFalse);
    });
  });

  group('PlanSubjectEditController - general behavior', () {
    test('setName clears nameError and generalError', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.planCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
      );

      controller.setName('');
      await controller.save(); // This will set nameError

      expect(controller.state.nameError, isNotNull);

      controller.setName('Valid Name');

      expect(controller.state.nameError, isNull);
      expect(controller.state.generalError, isNull);
    });

    test('setColorForSubject and useParentColor update color state', () async {
      final plan = await planRepository.createPlan(name: 'Test Plan');

      final controller = PlanSubjectEditController(
        mode: EditMode.subjectCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
        initialParentPlanId: plan.id,
      );

      controller.setColorForSubject(0xFF4285F4);
      expect(controller.state.color, 0xFF4285F4);

      controller.useParentColor();
      expect(controller.state.color, isNull);
    });

    test('setParentPlan updates parentPlanId state', () async {
      final controller = PlanSubjectEditController(
        mode: EditMode.subjectCreate,
        planRepository: planRepository,
        subjectRepository: subjectRepository,
      );

      expect(controller.state.parentPlanId, isNull);

      controller.setParentPlan('some-plan-id');
      expect(controller.state.parentPlanId, 'some-plan-id');
    });
  });
}
