import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart';
import 'package:studymates/features/plans/data/drift_plan_repository.dart';
import 'package:studymates/features/plans/domain/name_validation_exception.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

void main() {
  late AppDatabase db;
  late DriftPlanRepository repository;
  late int currentTime;

  setUp(() async {
    currentTime = 100000;
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftPlanRepository(db, clock: () => currentTime);
  });

  tearDown(() async {
    await db.close();
  });

  group('DriftPlanRepository - T-08c (create, read, watch)', () {
    test('create works and trims the name', () async {
      final plan = await repository.createPlan(name: '  BCS  ');
      expect(plan.name, 'BCS');
      expect(plan.createdAt, currentTime);
      expect(plan.updatedAt, currentTime);
      expect(plan.isArchived, isFalse);
      expect(plan.isDefault, isFalse);
    });

    test('the General seed exists and sorts first', () async {
      final plans = await repository.watchPlans().first;
      expect(plans.isNotEmpty, isTrue);
      expect(plans.first.name, 'General');
      expect(plans.first.isDefault, isTrue);
    });

    test(
      'duplicate name differing only by case fails with E_NAME_TAKEN',
      () async {
        await repository.createPlan(name: 'BCS');
        try {
          await repository.createPlan(name: 'bcs');
          fail('Should have thrown RepositoryException');
        } on RepositoryException catch (e) {
          expect(e.code, ValidationCode.eNameTaken);
        }
      },
    );

    test('a name that collides with an ARCHIVED plan fails', () async {
      final plan = await repository.createPlan(name: 'History');
      await repository.setPlanArchived(plan.id, archived: true);

      try {
        await repository.createPlan(name: 'history');
        fail('Should have thrown RepositoryException');
      } on RepositoryException catch (e) {
        expect(e.code, ValidationCode.eNameTaken);
      }
    });

    test('empty and 41-character names fail with E_NAME_EMPTY', () async {
      // Empty
      try {
        await repository.createPlan(name: '   ');
        fail('Should have thrown NameValidationException');
      } on NameValidationException catch (e) {
        expect(e.code, ValidationCode.eNameEmpty);
      }

      // 41 characters
      final longName = 'a' * 41;
      try {
        await repository.createPlan(name: longName);
        fail('Should have thrown NameValidationException');
      } on NameValidationException catch (e) {
        expect(e.code, ValidationCode.eNameEmpty);
      }
    });

    test('default color and icon applied', () async {
      final plan = await repository.createPlan(name: 'Math');
      expect(plan.color, 0xFF5B5BD6);
      expect(plan.icon, 'book');
    });

    test('watchPlans emits again after an insert', () async {
      final emissions = <List<dynamic>>[];
      final subscription = repository.watchPlans().listen(emissions.add);

      // Allow initial event to arrive
      await pumpEventQueue();
      expect(emissions, hasLength(1));
      expect(emissions.first, hasLength(1));

      await repository.createPlan(name: 'Physics');
      await pumpEventQueue();

      expect(emissions, hasLength(2));
      expect(emissions[1], hasLength(2));

      await subscription.cancel();
    });

    test('getPlan returns null for an unknown id', () async {
      final plan = await repository.getPlan('unknown-id');
      expect(plan, isNull);
    });

    test(
      'watchPlans hides archived by default and shows them with flag',
      () async {
        final plan = await repository.createPlan(name: 'Chemistry');

        // Archive directly via Drift
        await (db.update(db.plans)..where((p) => p.id.equals(plan.id))).write(
          const PlansCompanion(isArchived: Value(true)),
        );

        final normalPlans = await repository.watchPlans().first;
        expect(normalPlans.any((p) => p.id == plan.id), isFalse);

        final allPlans = await repository
            .watchPlans(includeArchived: true)
            .first;
        expect(allPlans.any((p) => p.id == plan.id), isTrue);
      },
    );
  });

  group('DriftPlanRepository - T-08d (rename, archive, delete)', () {
    test('rename works and updates updated_at', () async {
      final plan = await repository.createPlan(name: 'Bio');
      currentTime = 200000;

      final renamed = await repository.renamePlan(plan.id, 'Biology');
      expect(renamed.name, 'Biology');
      expect(renamed.updatedAt, 200000);
      expect(renamed.createdAt, 100000);

      final fetched = await repository.getPlan(plan.id);
      expect(fetched?.name, 'Biology');
    });

    test('setPlanColor updates the color and updated_at', () async {
      final plan = await repository.createPlan(name: 'Art');
      currentTime = 200000;

      final recolored = await repository.setPlanColor(plan.id, 0xFFEA4335);
      expect(recolored.color, 0xFFEA4335);
      expect(recolored.updatedAt, 200000);
      expect(recolored.createdAt, 100000);

      final fetched = await repository.getPlan(plan.id);
      expect(fetched?.color, 0xFFEA4335);
    });

    test('rename to the same name with different case is allowed', () async {
      final plan = await repository.createPlan(name: 'Math');
      final renamed = await repository.renamePlan(plan.id, 'MATH');
      expect(renamed.name, 'MATH');
    });

    test('rename to another plan name fails with E_NAME_TAKEN', () async {
      await repository.createPlan(name: 'Math');
      final plan2 = await repository.createPlan(name: 'English');

      try {
        await repository.renamePlan(plan2.id, 'math');
        fail('Should have thrown RepositoryException');
      } on RepositoryException catch (e) {
        expect(e.code, ValidationCode.eNameTaken);
      }
    });

    test('General can be renamed', () async {
      final plans = await repository.watchPlans().first;
      final general = plans.firstWhere((p) => p.isDefault);

      final renamed = await repository.renamePlan(general.id, 'Main Plan');
      expect(renamed.name, 'Main Plan');
      expect(renamed.isDefault, isTrue);
    });

    test('General cannot be archived (E_DEFAULT_PLAN)', () async {
      final plans = await repository.watchPlans().first;
      final general = plans.firstWhere((p) => p.isDefault);

      try {
        await repository.setPlanArchived(general.id, archived: true);
        fail('Should have thrown RepositoryException');
      } on RepositoryException catch (e) {
        expect(e.code, ValidationCode.eDefaultPlan);
      }
    });

    test('General cannot be deleted (E_DEFAULT_PLAN)', () async {
      final plans = await repository.watchPlans().first;
      final general = plans.firstWhere((p) => p.isDefault);

      try {
        await repository.deletePlan(general.id);
        fail('Should have thrown RepositoryException');
      } on RepositoryException catch (e) {
        expect(e.code, ValidationCode.eDefaultPlan);
      }
    });

    test('archive then unarchive', () async {
      final plan = await repository.createPlan(name: 'Physics');

      final archived = await repository.setPlanArchived(
        plan.id,
        archived: true,
      );
      expect(archived.isArchived, isTrue);

      final unarchived = await repository.setPlanArchived(
        plan.id,
        archived: false,
      );
      expect(unarchived.isArchived, isFalse);
    });

    test(
      'delete of an empty plan with 2 subjects removes plan and subjects',
      () async {
        final plan = await repository.createPlan(name: 'Empty Plan');

        // Add two subjects directly
        await db
            .into(db.subjects)
            .insert(
              SubjectsCompanion.insert(
                id: 'sub-1',
                planId: plan.id,
                name: 'Sub 1',
                createdAt: currentTime,
                updatedAt: currentTime,
              ),
            );
        await db
            .into(db.subjects)
            .insert(
              SubjectsCompanion.insert(
                id: 'sub-2',
                planId: plan.id,
                name: 'Sub 2',
                createdAt: currentTime,
                updatedAt: currentTime,
              ),
            );

        await repository.deletePlan(plan.id);

        expect(await repository.getPlan(plan.id), isNull);
        final remainingSubjects = await (db.select(
          db.subjects,
        )..where((s) => s.planId.equals(plan.id))).get();
        expect(remainingSubjects, isEmpty);
      },
    );

    test(
      'delete of a plan that has a session fails with E_HAS_SESSIONS',
      () async {
        final plan = await repository.createPlan(name: 'Plan With Session');

        await db
            .into(db.subjects)
            .insert(
              SubjectsCompanion.insert(
                id: 'sub-1',
                planId: plan.id,
                name: 'Sub 1',
                createdAt: currentTime,
                updatedAt: currentTime,
              ),
            );

        // Direct Drift insert for a completed session row
        await db
            .into(db.sessions)
            .insert(
              SessionsCompanion.insert(
                id: 'sess-1',
                planId: plan.id,
                subjectId: Value('sub-1'),
                startedAt: currentTime,
                endedAt: Value(currentTime + 1000),
                status: SessionStatus.completed,
                source: SessionSource.timer,
                createdAt: currentTime,
                updatedAt: currentTime,
              ),
            );

        try {
          await repository.deletePlan(plan.id);
          fail('Should have thrown RepositoryException');
        } on RepositoryException catch (e) {
          expect(e.code, ValidationCode.eHasSessions);
        }

        // Verify plan and subject are still there
        expect(await repository.getPlan(plan.id), isNotNull);
        final subjects = await (db.select(
          db.subjects,
        )..where((s) => s.planId.equals(plan.id))).get();
        expect(subjects, hasLength(1));
      },
    );

    test('a plan that has an ACTIVE (RUNNING) session also fails', () async {
      final plan = await repository.createPlan(
        name: 'Plan With Active Session',
      );

      await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              id: 'sess-active',
              planId: plan.id,
              startedAt: currentTime,
              status: SessionStatus.running,
              source: SessionSource.timer,
              createdAt: currentTime,
              updatedAt: currentTime,
            ),
          );

      try {
        await repository.deletePlan(plan.id);
        fail('Should have thrown RepositoryException');
      } on RepositoryException catch (e) {
        expect(e.code, ValidationCode.eHasSessions);
      }
    });

    test('unknown id gives E_NOT_FOUND', () async {
      try {
        await repository.renamePlan('unknown-id', 'New Name');
        fail('Should have thrown E_NOT_FOUND');
      } on RepositoryException catch (e) {
        expect(e.code, ValidationCode.eNotFound);
      }

      try {
        await repository.setPlanArchived('unknown-id', archived: true);
        fail('Should have thrown E_NOT_FOUND');
      } on RepositoryException catch (e) {
        expect(e.code, ValidationCode.eNotFound);
      }

      try {
        await repository.setPlanColor('unknown-id', 0xFFEA4335);
        fail('Should have thrown E_NOT_FOUND');
      } on RepositoryException catch (e) {
        expect(e.code, ValidationCode.eNotFound);
      }

      try {
        await repository.deletePlan('unknown-id');
        fail('Should have thrown E_NOT_FOUND');
      } on RepositoryException catch (e) {
        expect(e.code, ValidationCode.eNotFound);
      }
    });

    test('transaction rolls back on failure', () async {
      final plan = await repository.createPlan(name: 'Rollback Test Plan');

      await db
          .into(db.subjects)
          .insert(
            SubjectsCompanion.insert(
              id: 'sub-rollback',
              planId: plan.id,
              name: 'Sub Rollback',
              createdAt: currentTime,
              updatedAt: currentTime,
            ),
          );

      // Attempt transaction where subjects are deleted then exception is raised
      try {
        await db.transaction(() async {
          await (db.delete(
            db.subjects,
          )..where((s) => s.planId.equals(plan.id))).go();
          throw Exception('Forced failure inside transaction');
        });
      } catch (_) {}

      // Verify subject is still in database due to rollback
      final remainingSubjects = await (db.select(
        db.subjects,
      )..where((s) => s.planId.equals(plan.id))).get();
      expect(remainingSubjects, hasLength(1));
    });
  });
}
