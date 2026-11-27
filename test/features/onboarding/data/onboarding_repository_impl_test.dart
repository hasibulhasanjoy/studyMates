@Timeout(Duration(seconds: 20))
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/onboarding/data/onboarding_repository_impl.dart';
import 'package:studymates/features/onboarding/domain/onboarding_draft.dart';
import 'package:studymates/features/plans/data/drift_plan_repository.dart';
import 'package:studymates/features/plans/data/drift_subject_repository.dart';
import 'package:studymates/features/plans/domain/name_validation_exception.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/domain/subject_repository.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

void main() {
  late AppDatabase db;
  late PlanRepository planRepository;
  late SubjectRepository subjectRepository;
  late SettingsRepository settingsRepository;
  late DriftOnboardingRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    planRepository = DriftPlanRepository(db, clock: () => 1000);
    subjectRepository = DriftSubjectRepository(db, clock: () => 1000);
    settingsRepository = SettingsRepositoryImpl(db);
    repository = DriftOnboardingRepository(
      db,
      planRepository,
      subjectRepository,
      settingsRepository,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'plan and subject are created, last used recorded, day start saved',
    () async {
      await repository.complete(
        const OnboardingDraft(
          planName: 'BCS',
          planColorArgb: 0xFF2BB5A0,
          subjectName: 'English',
        ),
      );

      final List<Plan> plans = await planRepository.listPlans(
        includeArchived: true,
      );
      final Plan bcs = plans.firstWhere((Plan p) => p.name == 'BCS');
      expect(bcs.color, 0xFF2BB5A0);
      expect(bcs.icon, 'book');
      expect(bcs.isDefault, isFalse);

      final List<Subject> subjects = await subjectRepository
          .watchSubjects(bcs.id)
          .first;
      expect(subjects, hasLength(1));
      expect(subjects.single.name, 'English');
      expect(subjects.single.planId, bcs.id);
      expect(subjects.single.color, isNull);

      final AppSettings settings = await settingsRepository.read();
      expect(settings.lastPlanId, bcs.id);
      expect(settings.lastSubjectId, subjects.single.id);
      expect(settings.dayStartMinutes, 0);
      expect(settings.onboardingDone, isTrue);
    },
  );

  test(
    'plan only creates no subject and leaves last_subject_id null',
    () async {
      await repository.complete(const OnboardingDraft(planName: 'BCS'));

      final List<Plan> plans = await planRepository.listPlans(
        includeArchived: true,
      );
      final Plan bcs = plans.firstWhere((Plan p) => p.name == 'BCS');
      expect(await subjectRepository.watchSubjects(bcs.id).first, isEmpty);

      final AppSettings settings = await settingsRepository.read();
      expect(settings.lastPlanId, bcs.id);
      expect(settings.lastSubjectId, isNull);
      expect(settings.onboardingDone, isTrue);
    },
  );

  test(
    'an empty draft writes only onboarding_done and keeps General intact',
    () async {
      final List<Plan> before = await planRepository.listPlans(
        includeArchived: true,
      );
      expect(before, hasLength(1));

      await repository.complete(const OnboardingDraft());

      final List<Plan> after = await planRepository.listPlans(
        includeArchived: true,
      );
      expect(after, hasLength(1));
      expect(after.single.id, before.single.id);
      expect(after.single.name, defaultPlanName);
      expect(after.single.isDefault, isTrue);

      final AppSettings settings = await settingsRepository.read();
      expect(settings.onboardingDone, isTrue);
      expect(settings.lastPlanId, isNull);
      expect(settings.lastSubjectId, isNull);
      expect(settings.dayStartMinutes, 0);
    },
  );

  test('day start 240 is saved', () async {
    await repository.complete(
      const OnboardingDraft(planName: 'BCS', dayStartMinutes: 240),
    );
    expect((await settingsRepository.read()).dayStartMinutes, 240);
  });

  test('the default draft leaves day start at 0', () async {
    await repository.complete(const OnboardingDraft(planName: 'GK'));
    expect((await settingsRepository.read()).dayStartMinutes, 0);
  });

  test('a taken plan name throws E_NAME_TAKEN and writes nothing', () async {
    await expectLater(
      repository.complete(
        const OnboardingDraft(
          planName: 'GeNeRaL',
          subjectName: 'English',
          dayStartMinutes: 240,
        ),
      ),
      throwsA(
        isA<RepositoryException>().having(
          (RepositoryException e) => e.code,
          'code',
          ValidationCode.eNameTaken,
        ),
      ),
    );

    final List<Plan> plans = await planRepository.listPlans(
      includeArchived: true,
    );
    expect(plans, hasLength(1));
    expect(plans.single.name, defaultPlanName);

    final AppSettings settings = await settingsRepository.read();
    expect(settings.onboardingDone, isFalse);
    expect(settings.lastPlanId, isNull);
    expect(settings.dayStartMinutes, 0);
    expect(await db.select(db.settings).get(), isEmpty);
  });

  test('a 41-character name throws E_NAME_EMPTY and writes nothing', () async {
    await expectLater(
      repository.complete(
        OnboardingDraft(planName: 'a' * 41, dayStartMinutes: 240),
      ),
      throwsA(
        isA<NameValidationException>().having(
          (NameValidationException e) => e.code,
          'code',
          ValidationCode.eNameEmpty,
        ),
      ),
    );

    expect(await planRepository.listPlans(includeArchived: true), hasLength(1));
    final AppSettings settings = await settingsRepository.read();
    expect(settings.onboardingDone, isFalse);
    expect(settings.dayStartMinutes, 0);
    expect(await db.select(db.settings).get(), isEmpty);
  });

  test(
    'Bangla plan and subject names are saved and read back intact',
    () async {
      await repository.complete(
        const OnboardingDraft(planName: 'ইংরেজি', subjectName: 'বাংলা'),
      );

      final List<Plan> plans = await planRepository.listPlans(
        includeArchived: true,
      );
      final Plan plan = plans.firstWhere((Plan p) => p.name == 'ইংরেজি');
      final List<Subject> subjects = await subjectRepository
          .watchSubjects(plan.id)
          .first;
      expect(subjects.single.name, 'বাংলা');
    },
  );

  test('skipAll writes only onboarding_done', () async {
    expect(await db.select(db.settings).get(), isEmpty);

    await repository.skipAll();

    final List<SettingRow> rows = await db.select(db.settings).get();
    expect(rows, hasLength(1));
    expect(rows.single.key, 'onboarding_done');
    expect(rows.single.value, 'true');

    final AppSettings settings = await settingsRepository.read();
    expect(settings.onboardingDone, isTrue);
    expect(settings.lastPlanId, isNull);
    expect(settings.dayStartMinutes, 0);
    expect(await planRepository.listPlans(includeArchived: true), hasLength(1));
  });

  test('skipAll twice is harmless', () async {
    await repository.skipAll();
    await repository.skipAll();

    final List<SettingRow> rows = await db.select(db.settings).get();
    expect(rows, hasLength(1));
    expect((await settingsRepository.read()).onboardingDone, isTrue);
  });
}
