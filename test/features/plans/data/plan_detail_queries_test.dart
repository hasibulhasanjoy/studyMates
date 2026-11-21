import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/plans/data/drift_plan_repository.dart';
import 'package:studymates/features/plans/data/drift_subject_repository.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';

import '../../../core/db/db_test_utils.dart';

/// T-10 step 1: the watch-by-id queries behind the detail screens.
void main() {
  late AppDatabase db;
  late DriftPlanRepository planRepository;
  late DriftSubjectRepository subjectRepository;

  setUp(() {
    db = openMemoryDb();
    planRepository = DriftPlanRepository(db);
    subjectRepository = DriftSubjectRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('T-10 step 1: plan detail queries', () {
    test(
      'the plan stream emits the plan, then the new name after a rename',
      () async {
        final plan = await planRepository.createPlan(name: 'BCS');

        final emissions = <Plan?>[];
        final subscription = planRepository
            .watchPlan(plan.id)
            .listen(emissions.add);
        await pumpEventQueue();

        expect(emissions, hasLength(1));
        expect(emissions.single?.name, 'BCS');

        await planRepository.renamePlan(plan.id, 'BCS 2');
        await pumpEventQueue();

        expect(emissions.last?.name, 'BCS 2');

        await subscription.cancel();
      },
    );

    test('the plan stream emits null after the plan is deleted', () async {
      final plan = await planRepository.createPlan(name: 'BCS');

      final emissions = <Plan?>[];
      final subscription = planRepository
          .watchPlan(plan.id)
          .listen(emissions.add);
      await pumpEventQueue();

      expect(emissions.single?.id, plan.id);

      await planRepository.deletePlan(plan.id);
      await pumpEventQueue();

      expect(emissions.last, isNull);

      await subscription.cancel();
    });

    test(
      'the subjects stream emits a new subject after one is added',
      () async {
        final plan = await planRepository.createPlan(name: 'BCS');

        final emissions = <List<Subject>>[];
        final subscription = subjectRepository
            .watchSubjects(plan.id, includeArchived: true)
            .listen(emissions.add);
        await pumpEventQueue();

        expect(emissions.single, isEmpty);

        await subjectRepository.createSubject(planId: plan.id, name: 'English');
        await pumpEventQueue();

        expect(emissions.last.single.name, 'English');

        await subscription.cancel();
      },
    );

    test('an archived subject still appears in the stream', () async {
      final plan = await planRepository.createPlan(name: 'BCS');
      final subject = await subjectRepository.createSubject(
        planId: plan.id,
        name: 'English',
      );
      await subjectRepository.setSubjectArchived(subject.id, archived: true);

      final listed = await subjectRepository
          .watchSubjects(plan.id, includeArchived: true)
          .first;

      expect(listed, hasLength(1));
      expect(listed.single.id, subject.id);
      expect(listed.single.isArchived, isTrue);
    });

    test('the subject stream emits null after delete', () async {
      final plan = await planRepository.createPlan(name: 'BCS');
      final subject = await subjectRepository.createSubject(
        planId: plan.id,
        name: 'English',
      );

      final emissions = <Subject?>[];
      final subscription = subjectRepository
          .watchSubject(subject.id)
          .listen(emissions.add);
      await pumpEventQueue();

      expect(emissions.single?.id, subject.id);

      await subjectRepository.deleteSubject(subject.id);
      await pumpEventQueue();

      expect(emissions.last, isNull);

      await subscription.cancel();
    });

    test(
      'after a move the subject leaves the old plan stream and appears in the '
      'new one',
      () async {
        final oldPlan = await planRepository.createPlan(name: 'BCS');
        final newPlan = await planRepository.createPlan(name: 'IELTS');
        final subject = await subjectRepository.createSubject(
          planId: oldPlan.id,
          name: 'English',
        );

        final oldEmissions = <List<Subject>>[];
        final newEmissions = <List<Subject>>[];
        final oldSubscription = subjectRepository
            .watchSubjects(oldPlan.id, includeArchived: true)
            .listen(oldEmissions.add);
        final newSubscription = subjectRepository
            .watchSubjects(newPlan.id, includeArchived: true)
            .listen(newEmissions.add);
        await pumpEventQueue();

        expect(oldEmissions.single.single.id, subject.id);
        expect(newEmissions.single, isEmpty);

        await subjectRepository.moveSubject(subject.id, newPlan.id);
        await pumpEventQueue();

        expect(oldEmissions.last, isEmpty);
        expect(newEmissions.last.single.id, subject.id);

        await oldSubscription.cancel();
        await newSubscription.cancel();
      },
    );
  });
}
