import 'package:studymate/features/timer/domain/session.dart';
import 'package:studymate/features/timer/domain/validation_error.dart';

import 'edit_models.dart';
import 'manual_session_draft.dart';
import 'pending_undo.dart';

/// Thrown by [SessionEditRepository] when an edit is rejected.
///
/// [code] is the validation failure; [conflict] is set only for
/// [ValidationCode.eOverlap] and carries the earliest conflicting session
/// range. [message] is the spec template; for `E_OVERLAP` callers fill
/// `{date}`, `{start}` and `{end}` from [conflict] using their zone.
final class SessionEditException implements Exception {
  /// Creates an exception for [code].
  const SessionEditException(this.code, {this.conflict});

  /// The failing validation code.
  final ValidationCode code;

  /// The earliest conflicting range, only for `E_OVERLAP`.
  final OccupiedRange? conflict;

  /// The user-facing message template for [code].
  String get message => code.template;

  @override
  String toString() =>
      'SessionEditException(${code.code}${conflict == null ? '' : ', $conflict'})';
}

/// Persistence boundary for editing completed sessions (ticket T-20).
///
/// Every write captures the stored state as [EditOutcome.previous] inside the
/// same transaction (D14), so callers can offer Undo without a race. Only
/// COMPLETED sessions can be written through this repository (D9); RUNNING
/// and PAUSED sessions belong to the timer and recovery paths.
///
/// Failures are [SessionEditException]s carrying a [ValidationCode].
abstract interface class SessionEditRepository {
  /// Returns the stored snapshot of [sessionId], or null when the session
  /// does not exist.
  ///
  /// Active sessions (RUNNING/PAUSED) return null: a snapshot represents a
  /// completed session, whose segments are all closed.
  Future<SessionSnapshot?> getSnapshot(String sessionId);

  /// Returns the stored snapshot of [sessionId] whatever its status, or null
  /// when the session does not exist.
  ///
  /// Used by the Undo flow (T-23), which snapshots the session before an edit
  /// or a delete and must also see an active row to reject restoring over it.
  Future<SessionSnapshot?> getSessionSnapshot(String sessionId);

  /// Returns the earliest other session whose stored range overlaps
  /// `[startMs, endMs)`, or null when none does (functional spec I6).
  ///
  /// An ACTIVE session occupies `[startedAt, nowMs]`, so its open end counts
  /// as [nowMs] (T-21 decision D8). [sessionId] is the session being edited
  /// and is always excluded. Used by the edit screen's asynchronous overlap
  /// check; the save still performs the authoritative check.
  Future<OccupiedRange?> findOverlappingSession({
    required String sessionId,
    required int startMs,
    required int endMs,
    required int nowMs,
  });

  /// Replaces the completed session with [input]'s segments and header.
  ///
  /// Throws `E_NOT_FOUND` for a missing session, plan or subject;
  /// `E_SESSION_NOT_COMPLETED` for RUNNING/PAUSED;
  /// `E_SUBJECT_PLAN_MISMATCH` when the subject belongs to another plan;
  /// and the [EditRules] codes for an illegal segment list or note.
  Future<EditOutcome> saveEditedSession(SessionEditInput input);

  /// Merges the segment at [firstSegmentIndex] with the next one in
  /// chronological order, turning their pause into studied time (FR-EDT-11).
  ///
  /// Throws [ArgumentError] when [firstSegmentIndex] does not address a pair.
  /// Also throws the same codes as [saveEditedSession].
  Future<EditOutcome> mergeAdjacentSegments({
    required String sessionId,
    required int firstSegmentIndex,
  });

  /// Deletes the completed session; its segments go with it (CASCADE).
  ///
  /// [EditOutcome.current] is null. Throws `E_NOT_FOUND` when missing and
  /// `E_SESSION_NOT_COMPLETED` for RUNNING/PAUSED.
  Future<EditOutcome> deleteSession(String sessionId);

  /// Creates a COMPLETED, MANUAL session from [draft] (T-22, FR-EDT-3).
  ///
  /// Runs in ONE database transaction: it reads the clock, normalizes the
  /// draft (minute precision, trimmed note), validates the plan and subject
  /// in the same order as the timer start (`E_NOT_FOUND` for a missing plan
  /// or subject, `E_PLAN_ARCHIVED`, `E_SUBJECT_ARCHIVED`, then
  /// `E_SUBJECT_PLAN_MISMATCH` for I7), then re-validates the single segment
  /// against every stored session before inserting the session and its one
  /// segment. A stored active session occupies `[started_at, now]` (I6).
  ///
  /// Throws [SessionEditException] with one of the codes above, or
  /// `E_END_BEFORE_START`, `E_FUTURE`, `E_OVERLAP` or `E_NOTE_TOO_LONG`. On
  /// any failure the transaction rolls
  /// back and leaves no rows. Settings are never written: `last_plan_id` and
  /// `last_subject_id` keep their values.
  Future<Session> createManualSession(ManualSessionDraft draft);

  /// Restores [snapshot] exactly (Undo, FR-EDT-9): ids, every column and the
  /// segment list are written back in one transaction after re-validation
  /// (I6, I7; D13). Works both when the session still exists (Undo of an
  /// edit) and when it was deleted (Undo of a delete).
  ///
  /// Throws [ArgumentError] when [snapshot] is structurally inconsistent.
  /// Throws `E_ACTIVE_EXISTS` when the snapshot is ACTIVE and another session
  /// is active, `E_OVERLAP` when its range now overlaps another session, and
  /// `E_SESSION_NOT_COMPLETED` when the stored row with the same id is
  /// active. Throws [UndoFailedException] when the plan or subject
  /// disappeared or belongs to another plan (I7), and for any other write
  /// failure.
  Future<EditOutcome> restoreSession(SessionSnapshot snapshot);
}
