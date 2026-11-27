import '../../plans/domain/name_validation_exception.dart';
import '../../plans/domain/name_validator.dart';
import '../../timer/domain/validation_error.dart';

/// The plan color used by the T-09 Add Plan sheet when no swatch was chosen.
///
/// Equals Indigo in the theme tokens (an ARGB int, so the domain stays free
/// of Flutter imports).
const int kOnboardingDefaultPlanColorArgb = 0xFF5B5BD6;

/// Smallest valid [OnboardingDraft.dayStartMinutes] (12:00 AM).
const int kOnboardingDayStartMinMinutes = 0;

/// Largest valid [OnboardingDraft.dayStartMinutes] (11:59 PM).
const int kOnboardingDayStartMaxMinutes = 1439;

/// The in-memory draft of the onboarding flow (ticket T-36).
///
/// Nothing is written to the database while the user moves through the
/// steps. The screen keeps one draft, and [OnboardingRepository.complete]
/// commits it in a single transaction.
final class OnboardingDraft {
  const OnboardingDraft({
    this.planName = '',
    this.planColorArgb = kOnboardingDefaultPlanColorArgb,
    this.subjectName = '',
    this.dayStartMinutes = kOnboardingDayStartMinMinutes,
  });

  /// The plan name as typed, not trimmed.
  final String planName;

  /// The chosen plan color as an ARGB int.
  final int planColorArgb;

  /// The first subject name as typed, not trimmed.
  final String subjectName;

  /// Minutes after local midnight where the study day starts (0..1439).
  final int dayStartMinutes;

  /// Whether the trimmed plan name is non-empty.
  bool get hasPlan => planName.trim().isNotEmpty;

  /// Whether there is a plan and its trimmed subject name is non-empty.
  bool get hasSubject => hasPlan && subjectName.trim().isNotEmpty;

  /// Whether [dayStartMinutes] is inside 0..1439.
  bool get hasValidDayStart => isValidDayStartMinutes(dayStartMinutes);

  /// Returns a copy with the given fields replaced.
  OnboardingDraft copyWith({
    String? planName,
    int? planColorArgb,
    String? subjectName,
    int? dayStartMinutes,
  }) {
    return OnboardingDraft(
      planName: planName ?? this.planName,
      planColorArgb: planColorArgb ?? this.planColorArgb,
      subjectName: subjectName ?? this.subjectName,
      dayStartMinutes: dayStartMinutes ?? this.dayStartMinutes,
    );
  }

  /// Trims both names and drops the subject when there is no plan.
  OnboardingDraft normalized() {
    final String trimmedPlan = planName.trim();
    return OnboardingDraft(
      planName: trimmedPlan,
      planColorArgb: planColorArgb,
      subjectName: trimmedPlan.isEmpty ? '' : subjectName.trim(),
      dayStartMinutes: dayStartMinutes,
    );
  }

  /// Returns E_NAME_EMPTY when [raw] is not a plan name of 1..40 code
  /// points, otherwise null.
  static ValidationCode? planNameErrorCode(String raw) {
    return _nameErrorCode(raw);
  }

  /// Returns E_NAME_EMPTY when [raw] is a non-empty subject name that is
  /// not 1..40 code points, otherwise null. An empty subject is allowed
  /// (FR-SUB-5).
  static ValidationCode? subjectNameErrorCode(String raw) {
    if (raw.trim().isEmpty) return null;
    return _nameErrorCode(raw);
  }

  static ValidationCode? _nameErrorCode(String raw) {
    try {
      NameValidator.normalize(raw);
      return null;
    } on NameValidationException catch (error) {
      return error.code;
    }
  }
}

/// Whether [minutes] is a valid minute after local midnight (0..1439).
bool isValidDayStartMinutes(int minutes) {
  return minutes >= kOnboardingDayStartMinMinutes &&
      minutes <= kOnboardingDayStartMaxMinutes;
}
