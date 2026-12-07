import 'package:studymate/features/timer/domain/session.dart';
import 'package:studymate/features/timer/domain/subject_selection.dart';

/// Optional plan and subject change applied atomically when stopping a session.
final class PlanSubjectSelection {
  const PlanSubjectSelection({required this.planId, this.subjectId});

  final String planId;
  final String? subjectId;
}

/// Write/read interface for the timer session state machine.
///
/// - `start`, `pause`, `resume`, `stop`, `discard` run atomically in a DB
///   transaction and enforce invariants (I1-I4, I6, I7).
/// - `pause`, `resume`, `discard` take no id because at most one active
///   (RUNNING/PAUSED) session exists.
/// - `stop` takes `stopAt` captured by the caller (Stop pressed time), not the
///   Save time.
/// - Reads "now" from an injected clock, never directly from `DateTime.now()`.
abstract interface class TimerRepository {
  /// none -> RUNNING. Creates a TIMER session with one open segment [now, null).
  ///
  /// Saves last used plan/subject via settings. A null [subjectId] clears the
  /// last subject id.
  ///
  /// Validation order, shared with `createManualSession`: plan and subject
  /// existence, then archived flags, then I7, and only then the
  /// time-related rules. Throws `E_NOT_FOUND` (missing plan or subject),
  /// `E_PLAN_ARCHIVED`, `E_SUBJECT_ARCHIVED`, `E_SUBJECT_PLAN_MISMATCH` (I7),
  /// `E_ACTIVE_EXISTS` (I1) and `E_OVERLAP` (I6), and rolls back on failure.
  Future<Session> start({required String planId, String? subjectId});

  /// RUNNING -> PAUSED. Closes the open segment at `now`.
  ///
  /// Throws `InvalidTransitionException` if not RUNNING, or `E_END_BEFORE_START`
  /// if `now <= open segment start`.
  Future<Session> pause();

  /// PAUSED -> RUNNING. Opens a new segment at `now`.
  ///
  /// Throws `InvalidTransitionException` if not PAUSED, or validation errors if
  /// `now` is invalid relative to the last segment.
  Future<Session> resume();

  /// RUNNING/PAUSED -> COMPLETED.
  ///
  /// RUNNING: closes the open segment at [stopAtMs] (`stopAtMs > open.start`,
  /// `stopAtMs <= now`), sets `ended_at = stopAtMs`. PAUSED: ignores the stop
  /// instant and sets `ended_at` to the end of the last segment. A supplied
  /// [selection] updates the plan and subject in the same transaction. Note
  /// must be <= 280 chars. [stopAt] remains as a compatibility alias for T-11
  /// callers; new callers should use [stopAtMs].
  /// Throws `InvalidTransitionException` if no active session.
  Future<Session> stop({
    int? stopAtMs,
    int? stopAt,
    String? note,
    PlanSubjectSelection? selection,
  });

  /// Deletes the active RUNNING/PAUSED session (segments cascade).
  ///
  /// Throws `InvalidTransitionException` if no active session.
  Future<void> discard();

  /// Stream of the single RUNNING or PAUSED session with segments, or null.
  /// Re-emits on sessions or session_segments changes.
  Stream<Session?> watchActiveSession();

  /// COMPLETED sessions with `started_at` in [fromMs, toMs), each with ordered
  /// segments.
  Future<List<Session>> completedSessionsStartedBetween(int fromMs, int toMs);

  /// Watch variant of [completedSessionsStartedBetween]. Re-emits on
  /// sessions or session_segments changes.
  Stream<List<Session>> watchCompletedSessionsStartedBetween(
    int fromMs,
    int toMs,
  );

  /// Stream of the distinct `(planId, subjectId)` pairs used by sessions,
  /// most recently started first (T-13 Subject Picker "Recent" row).
  ///
  /// All session statuses (RUNNING, PAUSED, COMPLETED) and both sources
  /// contribute. A null [SubjectSelection.subjectId] is its own pair, distinct
  /// from a real subject of the same plan.
  ///
  /// [limit] caps the number of pairs the query returns (30 by default). The
  /// picker validates and filters the pairs afterwards and then takes the top
  /// few, so this is intentionally larger than the number of chips shown.
  /// Re-emits on sessions changes.
  Stream<List<SubjectSelection>> watchRecentSelections({int limit = 30});
}
