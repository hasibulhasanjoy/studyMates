import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/id/new_id.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/core/time/minute_precision.dart';
import 'package:studymates/features/logs/data/session_edit_providers.dart';
import 'package:studymates/features/logs/domain/draft_validation.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/log_repository.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/logs/domain/session_draft.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/logs/domain/study_day_shift.dart';
import 'package:studymates/features/logs/presentation/log_providers.dart';
import 'package:studymates/features/logs/presentation/providers/session_actions.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

/// Streams the plan shown in the header, including archived plans.
///
/// The Subject picker excludes archived entries, but a stored session must
/// still show its original names and colors (decision D16).
final sessionPlanProvider = StreamProvider.autoDispose.family<Plan?, String>(
  (Ref ref, String id) => ref.watch(planRepositoryProvider).watchPlan(id),
);

/// Streams the subject shown in the header, including archived subjects.
final sessionSubjectProvider = StreamProvider.autoDispose.family<Subject?, String>(
  (Ref ref, String id) =>
      ref.watch(subjectRepositoryProvider).watchSubject(id),
);

/// Builds the initial draft of a session (ticket T-21).
///
/// The default is [SessionDraft.fromSession]. T-22 (manual add) can pass its
/// own factory through [SessionDetailArgs] without changing this screen.
typedef SessionDraftFactory =
    SessionDraft Function(Session session, int nowMs);

/// Arguments of the Session Detail screen controller (ticket T-21).
///
/// Equality is by [sessionId] and factory identity, so rebuilding the screen
/// with an equal argument keeps the same auto-dispose provider state.
final class SessionDetailArgs {
  /// Creates the arguments for [sessionId].
  const SessionDetailArgs(this.sessionId, {this.draftFactory});

  /// Id of the session to show.
  final String sessionId;

  /// Optional draft factory; null uses [SessionDraft.fromSession].
  final SessionDraftFactory? draftFactory;

  @override
  bool operator ==(Object other) =>
      other is SessionDetailArgs &&
      other.sessionId == sessionId &&
      identical(other.draftFactory, draftFactory);

  @override
  int get hashCode => Object.hash(sessionId, draftFactory);

  @override
  String toString() => 'SessionDetailArgs($sessionId)';
}

/// The phase of the Session Detail screen (ticket T-21).
enum SessionDetailStatus {
  /// Reading the session.
  loading,

  /// Loaded; [SessionDetailState.draft] is editable (or read-only).
  ready,

  /// The session id does not exist (E_NOT_FOUND).
  notFound,

  /// Reading failed; [SessionDetailState.errorMessage] explains it.
  error,

  /// Saved; the screen must pop (decision D12).
  saved,

  /// Deleted; the screen must pop (decision D12).
  deleted,
}

/// Immutable state of the Session Detail screen (ticket T-21).
final class SessionDetailState {
  /// Creates a state. [issues] is copied unmodifiable.
  SessionDetailState({
    required this.status,
    this.original,
    this.originalDraft,
    this.draft,
    List<DraftIssue> issues = const <DraftIssue>[],
    this.isReadOnly = false,
    this.isCheckingOverlap = false,
    this.isSaving = false,
    this.isDeleting = false,
    this.studyDayShift,
    this.errorMessage,
  }) : issues = List<DraftIssue>.unmodifiable(issues);

  /// The loading state.
  factory SessionDetailState.loading() =>
      SessionDetailState(status: SessionDetailStatus.loading);

  /// Current phase.
  final SessionDetailStatus status;

  /// The stored session as read (plan and subject names included).
  final LogSessionItem? original;

  /// The baseline for dirty checking and the study-day shift note.
  final SessionDraft? originalDraft;

  /// The edited draft, or null before loading.
  final SessionDraft? draft;

  /// Segment-level and session-level issues, in display order.
  final List<DraftIssue> issues;

  /// True for RUNNING/PAUSED sessions (decision D2).
  final bool isReadOnly;

  /// True while the asynchronous overlap check runs (decision D8).
  final bool isCheckingOverlap;

  /// True while `saveEditedSession` runs.
  final bool isSaving;

  /// True while `deleteSession` runs.
  final bool isDeleting;

  /// The new study day when the first start moved across the day boundary.
  final DateTime? studyDayShift;

  /// A load, save or delete failure that is not a §15 validation issue.
  final String? errorMessage;

  /// True when the draft differs from the stored baseline (D10, D12).
  bool get isDirty {
    final SessionDraft? current = draft;
    final SessionDraft? baseline = originalDraft;
    return current != null &&
        baseline != null &&
        current.isDirtyAgainst(baseline);
  }

  /// False while loading/saving, when read-only, dirty or invalid.
  bool get canSave =>
      status == SessionDetailStatus.ready &&
      !isReadOnly &&
      !isSaving &&
      !isDeleting &&
      !isCheckingOverlap &&
      isDirty &&
      issues.isEmpty;

  /// Delete is offered only for an editable, idle session (D2).
  bool get canDelete =>
      status == SessionDetailStatus.ready &&
      !isReadOnly &&
      !isSaving &&
      !isDeleting;

  /// Segment-level issues keyed by segment key.
  DraftIssue? issueFor(String segmentKey) {
    for (final DraftIssue issue in issues) {
      if (issue.segmentKey == segmentKey) return issue;
    }
    return null;
  }

  /// Session-level issues (shown above the segment list).
  List<DraftIssue> get sessionIssues => <DraftIssue>[
    for (final DraftIssue issue in issues)
      if (issue.isSessionLevel) issue,
  ];

  /// Returns a copy with the given fields replaced.
  SessionDetailState copyWith({
    SessionDetailStatus? status,
    Object? original = _unset,
    Object? originalDraft = _unset,
    Object? draft = _unset,
    List<DraftIssue>? issues,
    bool? isReadOnly,
    bool? isCheckingOverlap,
    bool? isSaving,
    bool? isDeleting,
    Object? studyDayShift = _unset,
    Object? errorMessage = _unset,
  }) {
    return SessionDetailState(
      status: status ?? this.status,
      original: identical(original, _unset)
          ? this.original
          : original as LogSessionItem?,
      originalDraft: identical(originalDraft, _unset)
          ? this.originalDraft
          : originalDraft as SessionDraft?,
      draft: identical(draft, _unset) ? this.draft : draft as SessionDraft?,
      issues: issues ?? this.issues,
      isReadOnly: isReadOnly ?? this.isReadOnly,
      isCheckingOverlap: isCheckingOverlap ?? this.isCheckingOverlap,
      isSaving: isSaving ?? this.isSaving,
      isDeleting: isDeleting ?? this.isDeleting,
      studyDayShift: identical(studyDayShift, _unset)
          ? this.studyDayShift
          : studyDayShift as DateTime?,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }

  static const Object _unset = Object();
}

/// Reads, validates and saves one session (ticket T-21).
///
/// Segment validation is synchronous on every change (decision D8). The
/// overlap check is asynchronous and revision-guarded so a stale answer can
/// never re-enable Save; the repository still validates on save.
final class SessionDetailController extends Notifier<SessionDetailState> {
  /// Creates the controller for [args].
  SessionDetailController(this.args);

  /// Screen arguments (session id and optional draft factory).
  final SessionDetailArgs args;

  /// Length of a new segment when the user does not change the defaults.
  static const int newSegmentLengthMs = 15 * kMillisecondsPerMinute;

  late final LogRepository _logs;
  late final SessionEditRepository _edits;
  late final SessionActions _actions;
  late final Clock _clock;
  late final ZoneRules _zone;
  late final int _dayStartMinutes;

  bool _isLoading = false;

  /// Incremented for every overlap check; only the newest one may write.
  int _overlapRevision = 0;

  @override
  SessionDetailState build() {
    _logs = ref.read(logRepositoryProvider);
    _edits = ref.read(sessionEditRepositoryProvider);
    _actions = ref.read(sessionActionsProvider);
    _clock = ref.read(clockProvider);
    _zone = ref.read(zoneRulesProvider);
    _dayStartMinutes = ref.read(dayStartMinutesProvider);
    return SessionDetailState.loading();
  }

  /// Reads the session once; safe to call again after a load failure.
  Future<void> load() async {
    if (_isLoading) return;
    switch (state.status) {
      case SessionDetailStatus.ready:
      case SessionDetailStatus.saved:
      case SessionDetailStatus.deleted:
        return;
      case SessionDetailStatus.loading:
        // Not started yet (build) or already covered by [_isLoading].
        break;
      case SessionDetailStatus.notFound:
      case SessionDetailStatus.error:
        break;
    }

    _isLoading = true;
    state = SessionDetailState.loading();
    try {
      final LogSessionItem? item = await _logs.getSession(args.sessionId);
      if (!ref.mounted) return;
      if (item == null) {
        state = SessionDetailState(
          status: SessionDetailStatus.notFound,
          errorMessage: ValidationCode.eNotFound.template,
        );
        return;
      }

      final int nowMs = _clock();
      final SessionDraftFactory factory =
          args.draftFactory ?? _defaultDraft;
      final SessionDraft baseline = factory(item.session, nowMs);
      final bool readOnly = item.session.status != SessionStatus.completed;
      state = SessionDetailState(
        status: SessionDetailStatus.ready,
        original: item,
        originalDraft: baseline,
        draft: baseline,
        issues: validateDraft(draft: baseline, nowMs: nowMs),
        isReadOnly: readOnly,
        isCheckingOverlap: !readOnly,
      );
      if (!readOnly) _startOverlapCheck(baseline);
    } catch (error) {
      if (!ref.mounted) return;
      state = SessionDetailState(
        status: SessionDetailStatus.error,
        errorMessage: 'Could not open this session. Try again.',
      );
    } finally {
      _isLoading = false;
    }
  }

  /// Replaces the plan/subject pair with the picker result.
  void setSubjectSelection(SubjectSelection selection) {
    final SessionDraft? draft = state.draft;
    if (draft == null || state.isReadOnly) return;
    _applyDraft(
      draft.copyWith(
        planId: selection.planId,
        subjectId: selection.subjectId,
      ),
    );
  }

  /// Replaces the note text as typed (trimmed only on save).
  void setNote(String note) {
    final SessionDraft? draft = state.draft;
    if (draft == null || state.isReadOnly) return;
    _applyDraft(draft.copyWith(note: note));
  }

  /// Applies the result of the segment edit sheet.
  void updateSegment(DraftSegment segment) {
    final SessionDraft? draft = state.draft;
    if (draft == null || state.isReadOnly) return;
    _applyDraft(draft.updateSegment(segment.key, segment.startMs, segment.endMs));
  }

  /// Appends a segment (caller supplies the key so the sheet can be opened).
  void addSegment(DraftSegment segment) {
    final SessionDraft? draft = state.draft;
    if (draft == null || state.isReadOnly) return;
    _applyDraft(
      draft.addSegment(segment.startMs, segment.endMs, key: segment.key),
    );
  }

  /// Removes [key]; the last segment cannot be removed (D6).
  void removeSegment(String key) {
    final SessionDraft? draft = state.draft;
    if (draft == null || state.isReadOnly) return;
    _applyDraft(draft.removeSegment(key));
  }

  /// Removes the pause after [key] in the draft only (D7).
  void mergeWithNext(String key) {
    final SessionDraft? draft = state.draft;
    if (draft == null || state.isReadOnly) return;
    _applyDraft(draft.mergeWithNext(key));
  }

  /// Defaults for the add sheet: last end to +15 min, clamped to now (D3).
  DraftSegment newSegmentDraft() {
    final int nowMs = _clock();
    final int? lastEnd = state.draft?.lastEndMs;
    if (lastEnd == null) {
      return DraftSegment(
        key: newId(),
        startMs: nowMs - newSegmentLengthMs,
        endMs: nowMs,
      );
    }
    final int endMs = lastEnd + newSegmentLengthMs;
    return DraftSegment(
      key: newId(),
      startMs: lastEnd,
      endMs: endMs > nowMs ? nowMs : endMs,
    );
  }

  /// Discards the edits and restores the stored baseline (D11).
  void discardChanges() {
    final SessionDraft? baseline = state.originalDraft;
    if (baseline == null) return;
    _overlapRevision += 1;
    final int nowMs = _clock();
    state = state.copyWith(
      draft: baseline,
      issues: validateDraft(draft: baseline, nowMs: nowMs),
      isCheckingOverlap: false,
      studyDayShift: null,
      errorMessage: null,
    );
    _startOverlapCheck(baseline);
  }

  /// Saves the draft; on a §15 rejection stays on the screen with the issue.
  Future<void> save() async {
    if (!state.canSave) return;
    final SessionDraft draft = state.draft!;
    _overlapRevision += 1;
    state = state.copyWith(
      isSaving: true,
      isCheckingOverlap: false,
      errorMessage: null,
    );
    try {
      await _actions.saveEdit(draft.toInput());
      if (!ref.mounted) return;
      final SessionDraft saved = draft.copyWith(
        note: _normalizeNote(draft.note),
      );
      state = SessionDetailState(
        status: SessionDetailStatus.saved,
        original: state.original,
        originalDraft: saved,
        draft: saved,
        isReadOnly: false,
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
        errorMessage: 'Could not save your changes. Try again.',
      );
    }
  }

  /// Deletes the session after the screen's confirmation dialog.
  Future<void> deleteSession() async {
    if (!state.canDelete) return;
    _overlapRevision += 1;
    state = state.copyWith(
      isDeleting: true,
      isCheckingOverlap: false,
      errorMessage: null,
    );
    try {
      await _actions.delete(args.sessionId);
      if (!ref.mounted) return;
      state = state.copyWith(
        status: SessionDetailStatus.deleted,
        isDeleting: false,
      );
    } on SessionEditException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isDeleting: false,
        errorMessage: error.message,
      );
    } catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isDeleting: false,
        errorMessage: 'Could not delete this session. Try again.',
      );
    }
  }

  SessionDraft _defaultDraft(Session session, int nowMs) =>
      SessionDraft.fromSession(session, nowMs: nowMs);

  /// Stores [next], recomputes the synchronous issues and the day shift.
  void _applyDraft(SessionDraft next) {
    final SessionDraft? previous = state.draft;
    final bool rangeChanged =
        previous == null ||
        previous.firstStartMs != next.firstStartMs ||
        previous.lastEndMs != next.lastEndMs;
    final int nowMs = _clock();
    final List<DraftIssue> syncIssues = validateDraft(
      draft: next,
      nowMs: nowMs,
    );

    if (rangeChanged) {
      _overlapRevision += 1;
    }
    final List<DraftIssue> issues = <DraftIssue>[
      ...syncIssues,
      if (!rangeChanged)
        ...state.issues.where(
          (DraftIssue issue) => issue.code == ValidationCode.eOverlap.code,
        ),
    ];
    final bool canCheck =
        rangeChanged && syncIssues.isEmpty && !state.isReadOnly;
    state = state.copyWith(
      draft: next,
      issues: issues,
      isCheckingOverlap: rangeChanged ? canCheck : state.isCheckingOverlap,
      studyDayShift: _shiftOf(next),
      errorMessage: null,
    );
    if (canCheck) _startOverlapCheck(next);
  }

  void _startOverlapCheck(SessionDraft draft) {
    if (state.isReadOnly || draft.segments.isEmpty) return;
    final int? startMs = draft.firstStartMs;
    final int? endMs = draft.lastEndMs;
    if (startMs == null || endMs == null) return;
    final int revision = _overlapRevision;
    unawaited(_runOverlapCheck(startMs, endMs, revision));
  }

  Future<void> _runOverlapCheck(
    int startMs,
    int endMs,
    int revision,
  ) async {
    final int nowMs = _clock();
    try {
      final OccupiedRange? conflict = await _edits.findOverlappingSession(
        sessionId: args.sessionId,
        startMs: startMs,
        endMs: endMs,
        nowMs: nowMs,
      );
      if (!ref.mounted || revision != _overlapRevision) return;
      state = state.copyWith(
        issues: <DraftIssue>[
          if (conflict != null)
            buildOverlapIssue(conflict, nowMs: nowMs, zone: _zone),
          ...state.issues.where(
            (DraftIssue issue) =>
                issue.code != ValidationCode.eOverlap.code,
          ),
        ],
        isCheckingOverlap: false,
      );
    } catch (error) {
      // The save performs the authoritative check (D8).
      if (!ref.mounted || revision != _overlapRevision) return;
      state = state.copyWith(isCheckingOverlap: false);
    }
  }

  DateTime? _shiftOf(SessionDraft draft) {
    final SessionDraft? baseline = state.originalDraft;
    final int? originalStart = baseline?.firstStartMs;
    final int? currentStart = draft.firstStartMs;
    if (originalStart == null || currentStart == null) return null;
    return studyDayShift(
      originalFirstStartMs: originalStart,
      draftFirstStartMs: currentStart,
      dayStartMinutes: _dayStartMinutes,
      zone: _zone,
    );
  }

  DraftIssue _issueOf(SessionEditException error) {
    final OccupiedRange? conflict = error.conflict;
    if (error.code == ValidationCode.eOverlap && conflict != null) {
      return buildOverlapIssue(conflict, nowMs: _clock(), zone: _zone);
    }
    return DraftIssue(code: error.code.code, message: error.message);
  }

  static String? _normalizeNote(String? note) {
    final String? trimmed = note?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

/// Controller of the Session Detail screen for one [SessionDetailArgs].
final sessionDetailControllerProvider = NotifierProvider.autoDispose
    .family<SessionDetailController, SessionDetailState, SessionDetailArgs>(
  SessionDetailController.new,
);
