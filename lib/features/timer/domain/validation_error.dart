library;

import 'session.dart';

/// Validation codes and user-facing messages (functional spec §15).

/// Every validation code of spec §15 plus `E_SEGMENT_ORDER` (added for
/// overlapping or misordered segments, which §15 does not cover).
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
  eNotFound('E_NOT_FOUND', 'This item no longer exists.'),
  eSegmentOrder(
    'E_SEGMENT_ORDER',
    'Segments must be in order and must not overlap, '
        'and only the last one can be open.',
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
