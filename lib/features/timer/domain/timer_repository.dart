import 'package:studymates/features/timer/domain/session.dart';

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
  /// last subject id. Throws `E_ACTIVE_EXISTS` (I1), `E_OVERLAP` (I6),
  /// validation/argument errors for I7 or bad input, and rolls back on failure.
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
  /// RUNNING: closes the open segment at [stopAt] (`stopAt > open.start`,
  /// `stopAt <= now`), sets `ended_at = stopAt`. PAUSED: ignores [stopAt], sets
  /// `ended_at` to the end of the last segment. Note must be <= 280 chars.
  /// Throws `InvalidTransitionException` if no active session.
  Future<Session> stop({required int stopAt, String? note});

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
}
