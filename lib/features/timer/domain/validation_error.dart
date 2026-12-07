library;

import 'session.dart';

/// Validation codes and user-facing messages (functional spec §15).

/// Every validation code of spec §15 plus the codes added by later tickets:
/// `E_SEGMENT_ORDER` (overlapping or misordered segments), `E_NOTE_TOO_LONG`,
/// `E_SESSION_NOT_COMPLETED` and `E_SUBJECT_PLAN_MISMATCH` (segment edits,
/// ticket T-20), `E_SESSION_NOT_ACTIVE` (finishing a session that is no
/// longer running or paused, ticket T-25), and `E_SUBJECT_ARCHIVED` (starting
/// or adding a session with an archived subject, FR-SUB-4/FR-PLN-4). §15 does
/// not cover these conditions.
///
/// [code] is the spec identifier. The [message] of each code is the exact
/// copy shown to the user; placeholders: `E_OVERLAP` fills `{date}`,
/// `{start}` and `{end}`.
enum ValidationCode {
  eEndBeforeStart('E_END_BEFORE_START', 'End time must be after start time.'),
  eFuture('E_FUTURE', 'Time cannot be in the future.'),
  eOverlap('E_OVERLAP', 'This overlaps your session on {date}, {start}-{end}.'),
  eNoTime('E_NO_TIME', 'The session must keep some studied time.'),
  eActiveExists(
    'E_ACTIVE_EXISTS',
    'Finish or discard your current session first.',
  ),
  eNameEmpty('E_NAME_EMPTY', 'Enter a name of 1 to 40 characters.'),
  eNameTaken('E_NAME_TAKEN', 'This name already exists.'),
  eHasSessions('E_HAS_SESSIONS', 'This has study logs. Archive it instead.'),
  eDefaultPlan(
    'E_DEFAULT_PLAN',
    'The default plan cannot be deleted or archived.',
  ),
  ePlanArchived(
    'E_PLAN_ARCHIVED',
    'This plan is archived. Unarchive it first.',
  ),
  eSubjectArchived(
    'E_SUBJECT_ARCHIVED',
    'This subject is archived. Unarchive it first.',
  ),
  eNotFound('E_NOT_FOUND', 'This item no longer exists.'),
  eSegmentOrder(
    'E_SEGMENT_ORDER',
    'Segments must be in order and must not overlap, '
        'and only the last one can be open.',
  ),
  eNoteTooLong('E_NOTE_TOO_LONG', 'Note must be 280 characters or fewer.'),
  eSessionNotCompleted(
    'E_SESSION_NOT_COMPLETED',
    'Finish this session before editing it.',
  ),
  eSubjectPlanMismatch(
    'E_SUBJECT_PLAN_MISMATCH',
    'This subject does not belong to the selected plan.',
  ),
  eSessionNotActive(
    'E_SESSION_NOT_ACTIVE',
    'This session is already finished.',
  );

  const ValidationCode(this.code, this.template);

  /// The spec identifier, e.g. `E_OVERLAP`.
  final String code;

  /// Message template; for [eOverlap] it still contains placeholders.
  final String template;

  /// Parses a stored string, failing loudly on unknown values.
  static ValidationCode fromStored(String value) {
    for (final code in ValidationCode.values) {
      if (code.code == value) return code;
    }
    throw ArgumentError.value(value, 'code', 'Unknown ValidationCode string');
  }
}

/// One validation failure: the code plus its message with placeholders
/// already filled, and optionally the conflicting session for [ValidationCode.eOverlap].
class ValidationError {
  const ValidationError(this.code, this.message, {this.conflictingSession});

  final ValidationCode code;
  final String message;

  /// Set only for `E_OVERLAP` conflicts.
  final Session? conflictingSession;

  @override
  bool operator ==(Object other) =>
      other is ValidationError &&
      code == other.code &&
      message == other.message &&
      conflictingSession == other.conflictingSession;

  @override
  int get hashCode => Object.hash(code, message, conflictingSession);

  @override
  String toString() => 'ValidationError(${code.code}, "$message")';
}
