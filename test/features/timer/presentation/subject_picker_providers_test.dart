import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/domain/subject_picker_logic.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';
import 'package:studymates/features/timer/presentation/subject_picker_providers.dart';

void main() {
  group('T-13: subject picker providers', () {
    late AppDatabase db;
    late ProviderContainer container;
    late ProviderSubscription<AsyncValue<SubjectPickerData>> keepAlive;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      // Force the lazy open so the seed migration creates the default plan.
      await db.select(db.plans).get();

      container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      keepAlive = container.listen(subjectPickerDataProvider, (_, __) {});
      addTearDown(() async {
        keepAlive.close();
        container.dispose();
        await db.close();
      });
    });

    /// Waits for [subjectPickerDataProvider] to hold data (optionally matching
    /// [where]) and returns it.
    Future<SubjectPickerData> data({
      bool Function(SubjectPickerData)? where,
    }) async {
      for (var i = 0; i < 300; i++) {
        final value = container.read(subjectPickerDataProvider).asData?.value;
        if (value != null && (where == null || where(value))) return value;
        await pumpEventQueue();
      }
      fail('subjectPickerDataProvider never produced the expected data');
    }

    /// Waits for [initialSubjectSelectionProvider] to match [where].
    Future<SubjectSelection?> initial({
      bool Function(SubjectSelection?)? where,
    }) async {
      for (var i = 0; i < 300; i++) {
        final value = container.read(initialSubjectSelectionProvider);
        if (where == null || where(value)) return value;
        await pumpEventQueue();
      }
      fail('initialSubjectSelectionProvider never reached the expected value');
    }

    test('excludes archived plans and subjects', () async {
      final plans = container.read(planRepositoryProvider);
      final subjects = container.read(subjectRepositoryProvider);

      final hiddenPlan = await plans.createPlan(name: 'BCS');
      await subjects.createSubject(planId: hiddenPlan.id, name: 'Hidden');
      await plans.setPlanArchived(hiddenPlan.id, archived: true);

      final ielts = await plans.createPlan(name: 'IELTS');
      await subjects.createSubject(planId: ielts.id, name: 'English');

      final value = await data(
        where: (d) => d.subjects.any((s) => s.name == 'English'),
      );

      final planNames = value.plans.map((p) => p.name).toList();
      expect(planNames, contains('General'));
      expect(planNames, contains('IELTS'));
      expect(planNames, isNot(contains('BCS')));

      final subjectNames = value.subjects.map((s) => s.name).toList();
      expect(subjectNames, contains('English'));
      expect(subjectNames, isNot(contains('Hidden')));
    });

    test('reflects a newly added subject reactively', () async {
      final plans = container.read(planRepositoryProvider);
      final subjects = container.read(subjectRepositoryProvider);
      final ielts = await plans.createPlan(name: 'IELTS');

      await data();

      final created = await subjects.createSubject(
        planId: ielts.id,
        name: 'Math',
      );

      final value = await data(
        where: (d) => d.subjects.any((s) => s.id == created.id),
      );
      expect(value.subjects.any((s) => s.name == 'Math'), isTrue);
    });

    test(
      'fresh database: initial selection is General with no subject',
      () async {
        final general =
            (await container.read(planRepositoryProvider).listPlans())
                .firstWhere((p) => p.isDefault);

        final value = await initial(
          where: (s) => s != null && s.planId == general.id,
        );

        expect(value, SubjectSelection(planId: general.id));
      },
    );

    test(
      'after saving last_plan_id and last_subject_id the pair is returned',
      () async {
        final plans = container.read(planRepositoryProvider);
        final subjects = container.read(subjectRepositoryProvider);
        final settings = container.read(settingsRepositoryProvider);

        final bcs = await plans.createPlan(name: 'BCS');
        final english = await subjects.createSubject(
          planId: bcs.id,
          name: 'English',
        );
        await settings.setLastUsed(planId: bcs.id, subjectId: english.id);

        final value = await initial(
          where: (s) =>
              s == SubjectSelection(planId: bcs.id, subjectId: english.id),
        );

        expect(value, SubjectSelection(planId: bcs.id, subjectId: english.id));
      },
    );

    test(
      'after archiving the last-used subject it degrades to plan-only',
      () async {
        final plans = container.read(planRepositoryProvider);
        final subjects = container.read(subjectRepositoryProvider);
        final settings = container.read(settingsRepositoryProvider);

        final bcs = await plans.createPlan(name: 'BCS');
        final english = await subjects.createSubject(
          planId: bcs.id,
          name: 'English',
        );
        await settings.setLastUsed(planId: bcs.id, subjectId: english.id);

        await initial(
          where: (s) =>
              s == SubjectSelection(planId: bcs.id, subjectId: english.id),
        );

        await subjects.setSubjectArchived(english.id, archived: true);

        final value = await initial(
          where: (s) => s == SubjectSelection(planId: bcs.id),
        );
        expect(value, SubjectSelection(planId: bcs.id));
      },
    );
  });
}
