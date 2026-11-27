import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../plans/domain/name_validation_exception.dart';
import '../../plans/domain/plan.dart';
import '../../plans/domain/repository_exception.dart';
import '../../plans/presentation/plan_error_messages.dart';
import '../../plans/presentation/providers/library_providers.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../timer/domain/validation_error.dart';
import '../data/onboarding_repository_impl.dart';
import '../domain/onboarding_draft.dart';
import '../domain/onboarding_repository.dart';

/// Builds the onboarding repository from the app database and the existing
/// plan, subject and settings repositories.
final onboardingRepositoryProvider = Provider<OnboardingRepository>((ref) {
  return DriftOnboardingRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(planRepositoryProvider),
    ref.watch(subjectRepositoryProvider),
    ref.watch(settingsRepositoryProvider),
  );
});

/// The three-step onboarding flow. Steps: 0 welcome, 1 plan + subject,
/// 2 day start.
final onboardingControllerProvider =
    NotifierProvider<OnboardingController, OnboardingFlowState>(
      OnboardingController.new,
    );

/// What the screen should do after a skip or finish.
enum OnboardingOutcome {
  /// The flow advanced to another step; do not navigate.
  continueFlow,

  /// Onboarding is committed; navigate to Today.
  done,

  /// The repository failed; stay on the current step and show an error.
  failed,

  /// A commit was already running; the second call did nothing.
  busy,
}

/// Immutable state of the onboarding flow.
final class OnboardingFlowState {
  const OnboardingFlowState({
    this.step = 0,
    this.draft = const OnboardingDraft(),
    this.planNameError,
    this.subjectNameError,
    this.isSaving = false,
    this.saveFailed = false,
  });

  /// 0 welcome, 1 plan and subject, 2 day start.
  final int step;

  /// The in-memory draft; nothing is persisted until finish/skip.
  final OnboardingDraft draft;

  /// Inline plan-name error, or null.
  final String? planNameError;

  /// Inline subject-name error, or null.
  final String? subjectNameError;

  /// True while a commit is in flight; all actions are disabled.
  final bool isSaving;

  /// True when the last commit failed.
  final bool saveFailed;

  OnboardingFlowState copyWith({
    int? step,
    OnboardingDraft? draft,
    Object? planNameError = _unset,
    Object? subjectNameError = _unset,
    bool? isSaving,
    bool? saveFailed,
  }) {
    return OnboardingFlowState(
      step: step ?? this.step,
      draft: draft ?? this.draft,
      planNameError: identical(planNameError, _unset)
          ? this.planNameError
          : planNameError as String?,
      subjectNameError: identical(subjectNameError, _unset)
          ? this.subjectNameError
          : subjectNameError as String?,
      isSaving: isSaving ?? this.isSaving,
      saveFailed: saveFailed ?? this.saveFailed,
    );
  }

  static const Object _unset = Object();
}

/// The state machine for the onboarding flow.
///
/// Holds no navigation and no `BuildContext`: the screen decides where to go
/// from the [OnboardingOutcome] returned by [skip] and [finish].
final class OnboardingController extends Notifier<OnboardingFlowState> {
  @override
  OnboardingFlowState build() => const OnboardingFlowState();

  OnboardingRepository get _repository =>
      ref.read(onboardingRepositoryProvider);

  void setPlanName(String name) {
    state = state.copyWith(
      draft: state.draft.copyWith(planName: name),
      planNameError: null,
      saveFailed: false,
    );
  }

  void setSubjectName(String name) {
    state = state.copyWith(
      draft: state.draft.copyWith(subjectName: name),
      subjectNameError: null,
      saveFailed: false,
    );
  }

  void setPlanColor(int argb) {
    state = state.copyWith(
      draft: state.draft.copyWith(planColorArgb: argb),
      saveFailed: false,
    );
  }

  void setDayStart(int minutes) {
    if (!isValidDayStartMinutes(minutes)) return;
    state = state.copyWith(
      draft: state.draft.copyWith(dayStartMinutes: minutes),
      saveFailed: false,
    );
  }

  /// Advances one step. Step 2 validates the draft before moving on.
  Future<void> next() async {
    if (state.isSaving || state.step >= 2) return;

    if (state.step == 0) {
      state = state.copyWith(step: 1);
      return;
    }

    final OnboardingDraft normalized = state.draft.normalized();

    // D5: both fields empty is the same as skipping step 2.
    if (!normalized.hasPlan) {
      state = state.copyWith(
        step: 2,
        planNameError: null,
        subjectNameError: null,
      );
      return;
    }

    if (OnboardingDraft.planNameErrorCode(normalized.planName) != null) {
      state = state.copyWith(
        planNameError: planErrorMessage(NameValidationException.eNameEmpty()),
      );
      return;
    }

    if (OnboardingDraft.subjectNameErrorCode(normalized.subjectName) != null) {
      state = state.copyWith(
        subjectNameError: planErrorMessage(
          NameValidationException.eNameEmpty(),
        ),
      );
      return;
    }

    final String? uniquenessError = await _checkPlanUniqueness(
      normalized.planName,
    );
    if (uniquenessError != null) {
      state = state.copyWith(planNameError: uniquenessError);
      return;
    }

    state = state.copyWith(
      step: 2,
      planNameError: null,
      subjectNameError: null,
      saveFailed: false,
    );
  }

  /// Goes back one step; clamps at the welcome step.
  void back() {
    if (state.step == 0) return;
    state = state.copyWith(
      step: state.step - 1,
      planNameError: null,
      subjectNameError: null,
    );
  }

  /// Skips the current step (D2/D3/D4).
  Future<OnboardingOutcome> skip() async {
    if (state.isSaving) return OnboardingOutcome.busy;

    if (state.step == 0) {
      return _runCommit(() => _repository.skipAll());
    }

    if (state.step == 1) {
      state = state.copyWith(
        step: 2,
        draft: OnboardingDraft(dayStartMinutes: state.draft.dayStartMinutes),
        planNameError: null,
        subjectNameError: null,
        saveFailed: false,
      );
      return OnboardingOutcome.continueFlow;
    }

    return _commit();
  }

  /// Commits the draft and marks onboarding done.
  Future<OnboardingOutcome> finish() => _commit();

  Future<OnboardingOutcome> _commit() async {
    if (state.isSaving) return OnboardingOutcome.busy;
    return _runCommit(() => _repository.complete(state.draft));
  }

  Future<OnboardingOutcome> _runCommit(Future<void> Function() action) async {
    state = state.copyWith(isSaving: true, saveFailed: false);
    try {
      await action();
      state = state.copyWith(isSaving: false, saveFailed: false);
      return OnboardingOutcome.done;
    } catch (_) {
      state = state.copyWith(isSaving: false, saveFailed: true);
      return OnboardingOutcome.failed;
    }
  }

  Future<String?> _checkPlanUniqueness(String name) async {
    try {
      final List<Plan> plans = await ref
          .read(planRepositoryProvider)
          .listPlans(includeArchived: true);
      final String lower = name.toLowerCase();
      final bool taken = plans.any(
        (Plan plan) => plan.name.toLowerCase() == lower,
      );
      if (!taken) return null;
      return planErrorMessage(
        const RepositoryException(
          ValidationCode.eNameTaken,
          'This name already exists.',
        ),
      );
    } catch (error) {
      return planErrorMessage(error);
    }
  }
}
