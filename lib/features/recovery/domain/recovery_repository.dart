import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

/// Thrown by [RecoveryRepository] when a finish or discard is rejected.
///
/// [code] is the validation failure; [conflict] is set only for
/// [ValidationCode.eOverlap] and carries the earliest conflicting session
/// range. [message] is the spec template; for `E_OVERLAP` callers fill
/// `{date}`, `{start}` and `{end}` from [conflict] using their zone.
final class RecoveryException implements Exception {
  /// Creates an exception for [code].
  const RecoveryException(this.code, {this.conflict});

  /// The failing validation code.
  final ValidationCode code;

  /// The earliest conflicting range, only for `E_OVERLAP`.
  final OccupiedRange? conflict;

  /// The user-facing message template for [code].
  String get message => code.template;

  @override
  String toString() =>
      'RecoveryException(${code.code}${conflict == null ? '' : ', $conflict'})';
}

/// Everything the Set end time screen needs about the active session.
///
/// [session] is RUNNING or PAUSED (a COMPLETED session yields no details).
/// [planName] and the colors are display data; [subjectName] is null when the
/// session has no subject or the stored subject no longer exists.
final class RecoverySessionDetails {
  /// Creates details; [others] is copied into an unmodifiable list.
  RecoverySessionDetails({
    required this.session,
    required this.planName,
    required this.planColorArgb,
    required this.subjectName,
    required this.subjectColorArgb,
    required List<OccupiedRange> others,
  }) : others = List<OccupiedRange>.unmodifiable(others);

  /// The active session with its live segments.
  final Session session;

  /// Name of the session's plan.
  final String planName;

  /// Plan color as an ARGB int.
  final int planColorArgb;

  /// Subject name, or null when the session has no subject.
  final String? subjectName;

  /// Subject color override as an ARGB int, or null.
  final int? subjectColorArgb;

  /// Ranges occupied by every other session, for the live overlap preview.
  final List<OccupiedRange> others;
}

/// Result of a successful [RecoveryRepository.recover].
final class RecoveryOutcome {
  /// Creates an outcome.
  const RecoveryOutcome({
    required this.durationMs,
    required this.endedAt,
    required this.studyDay,
  });

  /// Final studied time (I5), in milliseconds.
  final int durationMs;

  /// Final session end, equal to the last remaining segment's end (I4).
  final int endedAt;

  /// Study day the session counts toward, from its stored start (§11).
  final DateOnly studyDay;
}

/// Persistence boundary for finishing or discarding a forgotten session
/// (functional spec §8.5, ticket T-25).
///
/// Only RUNNING and PAUSED sessions can be written through this repository.
/// Every write happens in ONE transaction and re-checks the session state and
/// overlap there, so a concurrent stop/discard cannot be overwritten.
///
/// Failures are [RecoveryException]s carrying a [ValidationCode].
abstract interface class RecoveryRepository {
  /// Watches the active session for the Set end time screen.
  ///
  /// Emits null when the session does not exist or is no longer active (for
  /// example after the notification's Stop finished it). Otherwise emits the
  /// session, its display data and the other sessions' occupied ranges.
  Stream<RecoverySessionDetails?> watch(String sessionId);

  /// Finishes [sessionId] with the recovered segment plan ending at [endAt].
  ///
  /// Returns the final duration, end and study day. Throws `E_NOT_FOUND`,
  /// `E_SESSION_NOT_ACTIVE`, `E_FUTURE`, `E_END_BEFORE_START`, `E_NO_TIME` or
  /// `E_OVERLAP`. On any failure the transaction rolls back and the stored
  /// rows are unchanged. `last_plan_id` and `last_subject_id` are never
  /// written.
  Future<RecoveryOutcome> recover(String sessionId, int endAt);

  /// Deletes the active session and its segments (CASCADE).
  ///
  /// Throws `E_NOT_FOUND` when the session is gone and
  /// `E_SESSION_NOT_ACTIVE` when it is already COMPLETED.
  Future<void> discard(String sessionId);
}