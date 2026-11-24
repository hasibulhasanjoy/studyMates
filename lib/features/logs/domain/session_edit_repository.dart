import 'package:studymates/features/timer/domain/validation_error.dart';

import 'edit_models.dart';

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

  /// Restores [snapshot] exactly (Undo, FR-EDT-9): ids, timestamps, note and
  /// needs-review flag are written back after re-validation (D13).
  ///
  /// Throws [ArgumentError] when the snapshot is not COMPLETED or has no
  /// segment. Throws `E_NOT_FOUND` when the plan or subject disappeared,
  /// `E_SUBJECT_PLAN_MISMATCH`, and the [EditRules] codes when the range now
  /// overlaps another session or the note is too long.
  Future<EditOutcome> restoreSession(SessionSnapshot snapshot);
}
