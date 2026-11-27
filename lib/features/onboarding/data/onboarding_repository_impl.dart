import '../../../core/db/app_database.dart';
import '../../plans/domain/plan.dart';
import '../../plans/domain/plan_repository.dart';
import '../../plans/domain/subject.dart';
import '../../plans/domain/subject_repository.dart';
import '../../settings/domain/settings_repository.dart';
import '../domain/onboarding_draft.dart';
import '../domain/onboarding_repository.dart';

/// Drift implementation of [OnboardingRepository].
///
/// The implementation delegates to the existing plan, subject and settings
/// repositories, so trimming, the 1..40 character rule and case-insensitive
/// plan uniqueness are enforced by exactly the same code as T-08/T-09.
class DriftOnboardingRepository implements OnboardingRepository {
  DriftOnboardingRepository(
    this._db,
    this._planRepository,
    this._subjectRepository,
    this._settingsRepository,
  );

  final AppDatabase _db;
  final PlanRepository _planRepository;
  final SubjectRepository _subjectRepository;
  final SettingsRepository _settingsRepository;

  /// The icon every new plan starts with, matching the T-09 Add Plan sheet.
  static const String defaultPlanIcon = 'book';

  @override
  Future<void> complete(OnboardingDraft draft) async {
    final OnboardingDraft normalized = draft.normalized();

    await _db.transaction(() async {
      Plan? plan;
      Subject? subject;

      if (normalized.hasPlan) {
        plan = await _planRepository.createPlan(
          name: normalized.planName,
          color: normalized.planColorArgb,
          icon: defaultPlanIcon,
        );

        if (normalized.hasSubject) {
          subject = await _subjectRepository.createSubject(
            planId: plan.id,
            name: normalized.subjectName,
          );
        }
      }

      if (plan != null) {
        await _settingsRepository.setLastUsed(
          planId: plan.id,
          subjectId: subject?.id,
        );
      }

      // The settings repository owns the 0..1439 range check; an invalid
      // value throws here and rolls the whole transaction back.
      await _settingsRepository.setDayStartMinutes(normalized.dayStartMinutes);

      // Mark done LAST so a failure above never leaves onboarding done.
      await _settingsRepository.setOnboardingDone(true);
    });
  }

  @override
  Future<void> skipAll() => _settingsRepository.setOnboardingDone(true);
}
