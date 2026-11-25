import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/draft_validation.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/edit_rules.dart';
import 'package:studymates/features/logs/domain/manual_session_draft.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/domain/subject_repository.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

/// The phase of the Add session screen (ticket T-22).
enum ManualSessionStatus {
  /// Reading the defaults (last plan/subject, clock).
  loading,

  /// Ready to edit; [ManualSessionState.draft] is set.
  ready,

  /// Saved; the screen must pop with `true` so the Log can confirm.
  saved,

  /// Loading failed; [ManualSessionState.errorMessage] explains it.
  error,
}

/// Immutable state of the Add session screen (ticket T-22).
final class ManualSessionState {
  /// Creates a state. [issues] is copied unmodifiable.
  ManualSessionState({
    required this.status,
    this.draft,
    this.plan,
    this.subject,
    List<DraftIssue> issues = const <DraftIssue>[],
    this.isSaving = false,
    this.errorMessage,
  }) : issues = List<DraftIssue>.unmodifiable(issues);

  /// The loading state.
  factory ManualSessionState.loading() =>
      ManualSessionState(status: ManualSessionStatus.loading);

  /// Current phase.
  final ManualSessionStatus status;

  /// The single-segment draft, or null before loading.
  final ManualSessionDraft? draft;

  /// The plan shown in the header (never archived).
  final Plan? plan;

  /// The subject shown in the header, or null for "No subject".
  final Subject? subject;

  /// Session-level issues, in display order.
  final List<DraftIssue> issues;

  /// True while `createManualSession` runs.
  final bool isSaving;

  /// A load or save failure that is not a §15 validation issue.
  final String? errorMessage;

  /// True when the draft is loaded, idle and valid.
  bool get canSave =>
      status == ManualSessionStatus.ready &&
      draft != null &&
      !isSaving &&
      issues.isEmpty;

  /// Returns a copy with the given fields replaced.
  ManualSessionState copyWith({
    ManualSessionStatus? status,
    Object? draft = _unset,
    Object? plan = _unset,
    Object? subject = _unset,
    List<DraftIssue>? issues,
    bool? isSaving,
    Object? errorMessage = _unset,
  }) {
    return ManualSessionState(
      status: status ?? this.status,
      draft: identical(draft, _unset)
          ? this.draft
          : draft as ManualSessionDraft?,
      plan: identical(plan, _unset) ? this.plan : plan as Plan?,
      subject: identical(subject, _unset) ? this.subject : subject as Subject?,
      issues: issues ?? this.issues,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }

  @override
  String toString() =>
      'ManualSessionState($status, plan: ${plan?.id}, '
      'subject: ${subject?.id}, issues: ${issues.length})';

  static const Object _unset = Object();
}

/// Form state of the manual Add session flow (ticket T-22, FR-EDT-3).
///
/// A manual session has exactly one segment. Load resolves the defaults from
/// settings (last plan/subject, `now - 30 min`), every change re-validates
/// synchronously (minute precision, end after start, no future, note length),
/// and save calls the repository, which performs the authoritative overlap
/// check in its transaction (decision 8).
final class ManualSessionController extends Notifier<ManualSessionState> {
  late final SessionEditRepository _edits;
  late final PlanRepository _plans;
  late final SubjectRepository _subjects;
  late final SettingsRepository _settings;
  late final Clock _clock;
  late final ZoneRules _zone;

  bool _isLoading = false;

  @override
  ManualSessionState build() {
    _edits = ref.read(sessionEditRepositoryProvider);
    _plans = ref.read(planRepositoryProvider);
    _subjects = ref.read(subjectRepositoryProvider);
    _settings = ref.read(settingsRepositoryProvider);
    _clock = ref.read(clockProvider);
    _zone = ref.read(zoneRulesProvider);
    return ManualSessionState.loading();
  }

  /// Resolves the defaults once; safe to call again after a load failure.
  Future<void> load() async {
    if (_isLoading) return;
    switch (state.status) {
      case ManualSessionStatus.ready:
      case ManualSessionStatus.saved:
        return;
      case ManualSessionStatus.loading:
      case ManualSessionStatus.error:
        break;
    }

    _isLoading = true;
    state = ManualSessionState.loading();
    try {
      final AppSettings settings = await _settings.read();
      final List<Plan> plans = await _plans.listPlans();
      if (plans.isEmpty) {
        if (!ref.mounted) return;
        state = ManualSessionState(
          status: ManualSessionStatus.error,
          errorMessage: 'No plan available. Create a plan first.',
        );
        return;
      }
      final Plan defaultPlan = plans.firstWhere(
        (Plan plan) => plan.isDefault,
        orElse: () => plans.first,
      );

      Plan? lastPlan;
      final String? lastPlanId = settings.lastPlanId;
      if (lastPlanId != null) {
        lastPlan = await _plans.getPlan(lastPlanId);
      }
      Subject? lastSubject;
      final String? lastSubjectId = settings.lastSubjectId;
      if (lastSubjectId != null) {
        lastSubject = await _subjects.getSubject(lastSubjectId);
      }
      if (!ref.mounted) return;

      final ManualSessionDraft draft = ManualSessionDraft.defaults(
        nowMs: _clock(),
        defaultPlan: defaultPlan,
        lastPlan: lastPlan,
        lastSubject: lastSubject,
      );
      state = ManualSessionState(
        status: ManualSessionStatus.ready,
        draft: draft,
        plan: draft.planId == lastPlan?.id ? lastPlan : defaultPlan,
        subject: draft.subjectId == null ? null : lastSubject,
        issues: _syncIssues(draft),
      );
    } catch (error) {
      if (!ref.mounted) return;
      state = ManualSessionState(
        status: ManualSessionStatus.error,
        errorMessage: 'Could not open the add form. Try again.',
      );
    } finally {
      _isLoading = false;
    }
  }

  /// Replaces the plan/subject pair with the picker result.
  ///
  /// A subject that does not belong to the picked plan, or that disappeared,
  /// becomes "No subject" instead of an invalid row (I7).
  Future<void> setSubjectSelection(SubjectSelection selection) async {
    final ManualSessionDraft? draft = state.draft;
    if (draft == null || state.isSaving) return;

    final Plan? plan = await _plans.getPlan(selection.planId);
    if (!ref.mounted) return;
    if (plan == null || plan.isArchived) {
      _applyIssue(ValidationCode.eNotFound);
      return;
    }

    Subject? subject;
    if (selection.subjectId == null) {
      subject = null;
    } else if (selection.subjectId == draft.subjectId) {
      subject = state.subject;
    } else {
      subject = await _subjects.getSubject(selection.subjectId!);
      if (!ref.mounted) return;
    }
    if (subject != null && (subject.isArchived || subject.planId != plan.id)) {
      subject = null;
    }

    _applyDraft(
      draft.copyWith(planId: plan.id, subjectId: subject?.id),
      plan: plan,
      subject: subject,
      replacePair: true,
    );
  }

  /// Changes only the plan; a subject from another plan is cleared.
  ///
  /// The screen changes both through the Subject picker; this method exists so
  /// the invariant is explicit and testable.
  Future<void> setPlan(String planId) async {
    final ManualSessionDraft? draft = state.draft;
    if (draft == null || state.isSaving || draft.planId == planId) return;

    final Plan? plan = await _plans.getPlan(planId);
    if (!ref.mounted) return;
    if (plan == null || plan.isArchived) {
      _applyIssue(ValidationCode.eNotFound);
      return;
    }
    final Subject? subject = state.subject?.planId == plan.id
        ? state.subject
        : null;
    _applyDraft(
      draft.copyWith(planId: plan.id, subjectId: subject?.id),
      plan: plan,
      subject: subject,
      replacePair: true,
    );
  }

  /// Replaces the single segment range (the edit sheet result).
  void updateSegment({required int startMs, required int endMs}) {
    final ManualSessionDraft? draft = state.draft;
    if (draft == null || state.isSaving) return;
    _applyDraft(draft.copyWith(startMs: startMs, endMs: endMs));
  }

  /// Replaces the note text as typed (trimmed only on save).
  void setNote(String note) {
    final ManualSessionDraft? draft = state.draft;
    if (draft == null || state.isSaving) return;
    _applyDraft(draft.copyWith(note: note));
  }

  /// Saves the draft once; on a §15 rejection stays with the issue.
  Future<void> save() async {
    if (!state.canSave) return;
    final ManualSessionDraft draft = state.draft!.normalized();
    state = state.copyWith(isSaving: true, errorMessage: null);
    try {
      await _edits.createManualSession(draft);
      if (!ref.mounted) return;
      state = state.copyWith(
        status: ManualSessionStatus.saved,
        draft: draft,
        isSaving: false,
      );
    } on SessionEditException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSaving: false,
        issues: <DraftIssue>[
          _issueOf(error),
          ...state.issues.where(
            (DraftIssue issue) => issue.code != error.code.code,
          ),
        ],
      );
    } catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Could not save this session. Try again.',
      );
    }
  }

  /// Stores [next], its display plan/subject and the synchronous issues.
  void _applyDraft(
    ManualSessionDraft next, {
    Plan? plan,
    Subject? subject,
    bool replacePair = false,
  }) {
    final ManualSessionDraft? previous = state.draft;
    final bool rangeChanged =
        previous == null ||
        previous.startMs != next.startMs ||
        previous.endMs != next.endMs;
    final List<DraftIssue> syncIssues = _syncIssues(next);
    final List<DraftIssue> issues = <DraftIssue>[
      ...syncIssues,
      if (!rangeChanged)
        ...state.issues.where(
          (DraftIssue issue) => issue.code == ValidationCode.eOverlap.code,
        ),
    ];
    state = state.copyWith(
      draft: next,
      plan: replacePair ? plan : state.plan,
      subject: replacePair ? subject : state.subject,
      issues: issues,
      errorMessage: null,
    );
  }

  List<DraftIssue> _syncIssues(ManualSessionDraft draft) {
    final EditValidationResult result = EditRules.validateManualSession(
      draft: draft,
      nowMs: _clock(),
      otherSessions: const <OccupiedRange>[],
    );
    if (result is EditValid) return const <DraftIssue>[];
    final EditInvalid invalid = result as EditInvalid;
    return <DraftIssue>[
      DraftIssue(code: invalid.code.code, message: invalid.code.template),
    ];
  }

  void _applyIssue(ValidationCode code) {
    state = state.copyWith(
      issues: <DraftIssue>[
        DraftIssue(code: code.code, message: code.template),
        ...state.issues.where((DraftIssue issue) => issue.code != code.code),
      ],
      errorMessage: null,
    );
  }

  DraftIssue _issueOf(SessionEditException error) {
    final OccupiedRange? conflict = error.conflict;
    if (error.code == ValidationCode.eOverlap && conflict != null) {
      return buildOverlapIssue(conflict, nowMs: _clock(), zone: _zone);
    }
    return DraftIssue(code: error.code.code, message: error.message);
  }
}

/// Controller of the Add session screen (ticket T-22).
final manualSessionControllerProvider =
    NotifierProvider.autoDispose<ManualSessionController, ManualSessionState>(
      ManualSessionController.new,
    );
