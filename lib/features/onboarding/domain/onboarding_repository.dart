import 'onboarding_draft.dart';

/// Persists the onboarding flow (ticket T-36, FR-ONB-1).
///
/// Both methods are implemented on top of the existing settings and
/// plan/subject repositories so validation is not duplicated here.
abstract interface class OnboardingRepository {
  /// Commits [draft] and marks onboarding done, in ONE database transaction.
  ///
  /// In order: create the plan when the normalized draft has one, create its
  /// first subject when the draft has one, write `last_plan_id` /
  /// `last_subject_id`, write `day_start_minutes`, then write
  /// `onboarding_done = true` last.
  ///
  /// Throws the same typed errors as the plan repository (`E_NAME_EMPTY`,
  /// `E_NAME_TAKEN`). Any failure rolls the whole transaction back, so
  /// nothing is saved and onboarding is not marked done.
  Future<void> complete(OnboardingDraft draft);

  /// Marks onboarding done and changes nothing else.
  Future<void> skipAll();
}
