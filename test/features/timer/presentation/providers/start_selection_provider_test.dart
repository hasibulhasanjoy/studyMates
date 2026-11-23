import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/subject_repository.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';
import 'package:studymates/features/timer/presentation/providers/start_selection_provider.dart';

Future<SubjectSelection> selected(
  ProviderContainer container, {
  bool Function(SubjectSelection)? where,
}) async {
  for (var i = 0; i < 300; i++) {
    final value = container.read(startSelectionProvider);
    if (value.hasValue && (where == null || where(value.value!))) {
      return value.value!;
    }
    await pumpEventQueue();
  }
  fail('startSelectionProvider never produced the expected value');
}

Future<StartTarget> targeted(
  ProviderContainer container, {
  bool Function(StartTarget)? where,
}) async {
  final completer = Completer<StartTarget>();
  final subscription = container.listen(startTargetProvider, (_, value) {
    if (value != null &&
        !completer.isCompleted &&
        (where == null || where(value))) {
      completer.complete(value);
    }
  }, fireImmediately: true);
  addTearDown(subscription.close);
  return completer.future.timeout(
    const Duration(seconds: 10),
    onTimeout: () =>
        fail('startTargetProvider never produced the expected value'),
  );
}

void main() {
  group('start selection provider', () {
    late AppDatabase db;
    late ProviderContainer container;
    late SettingsRepository settings;
    late PlanRepository plans;
    late SubjectRepository subjects;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await db.select(db.plans).get(); // seed the default plan ("General")
      container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      settings = container.read(settingsRepositoryProvider);
      plans = container.read(planRepositoryProvider);
      subjects = container.read(subjectRepositoryProvider);
      addTearDown(() async {
        container.dispose();
        await db.close();
      });
    });

    test(
      'initial selection is the last plan and subject from settings',
      () async {
        final bcs = await plans.createPlan(name: 'BCS');
        final english = await subjects.createSubject(
          planId: bcs.id,
          name: 'English',
        );
        await settings.setLastUsed(planId: bcs.id, subjectId: english.id);

        final sel = await selected(
          container,
          where: (s) =>
              s == SubjectSelection(planId: bcs.id, subjectId: english.id),
        );
        expect(sel, SubjectSelection(planId: bcs.id, subjectId: english.id));

        final t = await targeted(
          container,
          where: (t) => t.plan.name == 'BCS' && t.subject?.name == 'English',
        );
        expect(t.plan.name, 'BCS');
        expect(t.subject?.name, 'English');
      },
    );

    test(
      'fresh database: initial selection is the default plan with no subject',
      () async {
        final general = (await plans.listPlans()).firstWhere(
          (p) => p.isDefault,
        );

        final sel = await selected(
          container,
          where: (s) => s.planId == general.id && s.subjectId == null,
        );
        expect(sel, SubjectSelection(planId: general.id, subjectId: null));
      },
    );

    test('archived last-used plan degrades to the default plan', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      await settings.setLastUsed(planId: bcs.id, subjectId: null);
      await selected(container, where: (s) => s.planId == bcs.id);

      await plans.setPlanArchived(bcs.id, archived: true);

      final t = await targeted(container, where: (t) => t.plan.isDefault);
      expect(t.plan.name, 'General');
    });

    test('missing last-used plan degrades to the default plan', () async {
      await settings.setLastUsed(planId: 'no-such-plan', subjectId: null);

      final t = await targeted(container, where: (t) => t.plan.isDefault);
      expect(t.plan.name, 'General');
    });

    test('archived last-used subject is dropped', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await settings.setLastUsed(planId: bcs.id, subjectId: english.id);
      await selected(container, where: (s) => s.subjectId == english.id);

      await subjects.setSubjectArchived(english.id, archived: true);

      final t = await targeted(
        container,
        where: (t) => t.plan.name == 'BCS' && t.subject == null,
      );
      expect(t.subject, isNull);
    });

    test('subject from another plan is dropped', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final ielts = await plans.createPlan(name: 'IELTS');
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await settings.setLastUsed(planId: ielts.id, subjectId: english.id);

      final t = await targeted(
        container,
        where: (t) => t.plan.name == 'IELTS' && t.subject == null,
      );
      expect(t.subject, isNull);
    });

    test('subject-less target works', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      await settings.setLastUsed(planId: bcs.id, subjectId: null);

      final t = await targeted(container, where: (t) => t.plan.name == 'BCS');
      expect(t.subject, isNull);
    });

    test('select updates the selection and the settings echo does not overwrite it', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      final english = await subjects.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      final ielts = await plans.createPlan(name: 'IELTS');

      await selected(container);
      container
          .read(startSelectionProvider.notifier)
          .select(ielts.id, subjectId: english.id);
      final sel = await selected(
        container,
        where: (s) =>
            s == SubjectSelection(planId: ielts.id, subjectId: english.id),
      );
      expect(sel, SubjectSelection(planId: ielts.id, subjectId: english.id));

      // The repository's settings echo (a different pair) must not overwrite.
      await settings.setLastUsed(planId: bcs.id, subjectId: null);
      await pumpEventQueue();
      final still = container.read(startSelectionProvider).value;
      expect(still, SubjectSelection(planId: ielts.id, subjectId: english.id));
    });

    test('renaming the plan changes the resolved name immediately', () async {
      final bcs = await plans.createPlan(name: 'BCS');
      await settings.setLastUsed(planId: bcs.id, subjectId: null);

      final t1 = await targeted(container, where: (t) => t.plan.name == 'BCS');
      expect(t1.plan.name, 'BCS');

      await plans.renamePlan(bcs.id, 'Bootcamp');

      final t2 = await targeted(
        container,
        where: (t) => t.plan.name == 'Bootcamp',
      );
      expect(t2.plan.id, bcs.id);
      expect(t2.plan.name, 'Bootcamp');
    });
  });
}
