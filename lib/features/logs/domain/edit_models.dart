import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

/// One segment of an edited session (ticket T-20).
///
/// [endAt] is never null: completed sessions have no open segment. [id] is a
/// stored segment id when the edit keeps that row, or null when the caller adds
/// a new segment and the repository must generate an id.
final class EditedSegment {
  /// Creates an edited segment.
  const EditedSegment({
    this.id,
    required this.startAt,
    required this.endAt,
  });

  /// Stored segment id, or null for a new segment.
  final String? id;

  /// UTC epoch milliseconds.
  final int startAt;

  /// UTC epoch milliseconds; always greater than [startAt] for a valid edit.
  final int endAt;

  @override
  bool operator ==(Object other) =>
      other is EditedSegment &&
      id == other.id &&
      startAt == other.startAt &&
      endAt == other.endAt;

  @override
  int get hashCode => Object.hash(id, startAt, endAt);

  @override
  String toString() => 'EditedSegment(${id ?? 'new'}: $startAt -> $endAt)';
}

/// A time range occupied by another session (functional spec §7.2 I6).
///
/// [endedAt] null means the session is ACTIVE: it occupies
/// `[startedAt, now]`. A completed session occupies
/// `[startedAt, endedAt]`, including the pauses inside it (D4).
final class OccupiedRange {
  /// Creates an occupied range.
  const OccupiedRange({
    required this.sessionId,
    required this.startedAt,
    this.endedAt,
  });

  /// Id of the session that occupies the range.
  final String sessionId;

  /// UTC epoch milliseconds.
  final int startedAt;

  /// UTC epoch milliseconds, or null while the session is active.
  final int? endedAt;

  @override
  bool operator ==(Object other) =>
      other is OccupiedRange &&
      sessionId == other.sessionId &&
      startedAt == other.startedAt &&
      endedAt == other.endedAt;

  @override
  int get hashCode => Object.hash(sessionId, startedAt, endedAt);

  @override
  String toString() =>
      'OccupiedRange($sessionId: $startedAt -> ${endedAt ?? 'active'})';
}

/// Result of validating an edited segment list (ticket T-20).
sealed class EditValidationResult {
  const EditValidationResult();
}

/// A legal edit, with the values derived by `EditRules.validate`.
final class EditValid extends EditValidationResult {
  /// Creates a valid result; [segments] is copied into an unmodifiable list
  /// in the same order the caller supplied.
  EditValid({
    required List<EditedSegment> segments,
    required this.startedAt,
    required this.endedAt,
    required this.durationMs,
    required this.note,
  }) : segments = List<EditedSegment>.unmodifiable(segments);

  /// The edited segments, unchanged order.
  final List<EditedSegment> segments;

  /// First segment start (I4).
  final int startedAt;

  /// Last segment end (I4).
  final int endedAt;

  /// Sum of segment lengths (I5).
  final int durationMs;

  /// Normalized note: trimmed, or null when blank.
  final String? note;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EditValid &&
        other.startedAt == startedAt &&
        other.endedAt == endedAt &&
        other.durationMs == durationMs &&
        other.note == note &&
        _listEquals(other.segments, segments);
  }

  @override
  int get hashCode {
    int hash = Object.hash(startedAt, endedAt, durationMs, note);
    for (final EditedSegment segment in segments) {
      hash = Object.hash(hash, segment);
    }
    return hash;
  }

  @override
  String toString() =>
      'EditValid($startedAt -> $endedAt, ${durationMs}ms, '
      '${segments.length} segments, note: $note)';
}

/// A rejected edit: the first failure in the fixed validation order.
final class EditInvalid extends EditValidationResult {
  /// Creates an invalid result. [conflict] is set only for `E_OVERLAP`.
  const EditInvalid(this.code, {this.conflict});

  /// The failing validation code.
  final ValidationCode code;

  /// The earliest conflicting session range, only for `E_OVERLAP`.
  final OccupiedRange? conflict;

  @override
  bool operator ==(Object other) =>
      other is EditInvalid && code == other.code && conflict == other.conflict;

  @override
  int get hashCode => Object.hash(code, conflict);

  @override
  String toString() =>
      'EditInvalid(${code.code}${conflict == null ? '' : ', $conflict'})';
}

/// A full copy of one stored segment, used by Undo snapshots (D13).
final class SegmentSnapshot {
  /// Creates a segment snapshot.
  const SegmentSnapshot({
    required this.id,
    required this.startAt,
    required this.endAt,
  });

  /// Stored segment id; Undo restores this exact id.
  final String id;

  /// UTC epoch milliseconds.
  final int startAt;

  /// UTC epoch milliseconds, or null for the open segment of a RUNNING
  /// session. Restoring writes the value back verbatim.
  final int? endAt;

  @override
  bool operator ==(Object other) =>
      other is SegmentSnapshot &&
      id == other.id &&
      startAt == other.startAt &&
      endAt == other.endAt;

  @override
  int get hashCode => Object.hash(id, startAt, endAt);

  @override
  String toString() => 'SegmentSnapshot($id: $startAt -> ${endAt ?? 'open'})';
}

/// A full copy of a stored session and its segments for Undo
/// (functional spec FR-EDT-9, decision D13).
///
/// [segments] are chronological and unmodifiable. The timestamps are the
/// stored values, so restoring the snapshot puts back `createdAt` and
/// `updatedAt` exactly. Undo only ever snapshots a COMPLETED session (the
/// edit and delete flows reject active ones), but the model can also carry an
/// active row so `restoreSession` can re-validate it (T-23).
final class SessionSnapshot {
  /// Creates a session snapshot; [segments] is copied into an unmodifiable
  /// list.
  SessionSnapshot({
    required this.id,
    required this.planId,
    required this.subjectId,
    required this.startedAt,
    required this.endedAt,
    required this.status,
    required this.source,
    required this.note,
    required this.needsReview,
    required this.createdAt,
    required this.updatedAt,
    required List<SegmentSnapshot> segments,
  }) : segments = List<SegmentSnapshot>.unmodifiable(segments);

  /// Session id; Undo restores this exact id.
  final String id;

  /// Plan id at snapshot time.
  final String planId;

  /// Subject id at snapshot time, or null.
  final String? subjectId;

  /// UTC epoch milliseconds; equals the first segment start (I4).
  final int startedAt;

  /// UTC epoch milliseconds, or null while the session is active (I4).
  final int? endedAt;

  /// Stored status; `restoreSession` re-checks an active one (T-23).
  final SessionStatus status;

  /// Stored source (TIMER or MANUAL).
  final SessionSource source;

  /// Stored note, or null.
  final String? note;

  /// Stored needs-review flag.
  final bool needsReview;

  /// UTC epoch milliseconds of the original insert.
  final int createdAt;

  /// UTC epoch milliseconds of the last stored write.
  final int updatedAt;

  /// Chronological, unmodifiable segment snapshots.
  final List<SegmentSnapshot> segments;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SessionSnapshot &&
        other.id == id &&
        other.planId == planId &&
        other.subjectId == subjectId &&
        other.startedAt == startedAt &&
        other.endedAt == endedAt &&
        other.status == status &&
        other.source == source &&
        other.note == note &&
        other.needsReview == needsReview &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        _listEquals(other.segments, segments);
  }

  @override
  int get hashCode {
    int hash = Object.hash(
      id,
      planId,
      subjectId,
      startedAt,
      endedAt,
      status,
      source,
      note,
      needsReview,
      createdAt,
      updatedAt,
    );
    for (final SegmentSnapshot segment in segments) {
      hash = Object.hash(hash, segment);
    }
    return hash;
  }

  @override
  String toString() =>
      'SessionSnapshot($id, ${status.name}, $startedAt -> ${endedAt ?? 'open'}, '
      '${segments.length} segments)';
}

/// Input of `SessionEditRepository.saveEditedSession`.
final class SessionEditInput {
  /// Creates the input; [segments] is copied into an unmodifiable list.
  SessionEditInput({
    required this.sessionId,
    required this.planId,
    required this.subjectId,
    required this.note,
    required List<EditedSegment> segments,
  }) : segments = List<EditedSegment>.unmodifiable(segments);

  /// Id of the completed session being edited.
  final String sessionId;

  /// Target plan id (may be archived).
  final String planId;

  /// Target subject id, or null for "No subject".
  final String? subjectId;

  /// Raw note; the rules trim it and map blank to null (D12).
  final String? note;

  /// The new segment list, in chronological order.
  final List<EditedSegment> segments;

  @override
  bool operator ==(Object other) =>
      other is SessionEditInput &&
      sessionId == other.sessionId &&
      planId == other.planId &&
      subjectId == other.subjectId &&
      note == other.note &&
      _listEquals(other.segments, segments);

  @override
  int get hashCode {
    int hash = Object.hash(sessionId, planId, subjectId, note);
    for (final EditedSegment segment in segments) {
      hash = Object.hash(hash, segment);
    }
    return hash;
  }

  @override
  String toString() =>
      'SessionEditInput($sessionId, ${segments.length} segments, note: $note)';
}

/// Result of a repository write (decision D14).
///
/// [previous] is the snapshot captured inside the write transaction, so Undo
/// needs no second read. It is null only when [restoreSession] recreates a
/// deleted session. [current] is null after a delete.
final class EditOutcome {
  /// Creates an outcome.
  const EditOutcome({this.previous, this.current});

  /// Stored state before the write, or null when restoring a deleted session.
  final SessionSnapshot? previous;

  /// Stored state after the write, or null after a delete.
  final SessionSnapshot? current;

  @override
  bool operator ==(Object other) =>
      other is EditOutcome &&
      previous == other.previous &&
      current == other.current;

  @override
  int get hashCode => Object.hash(previous, current);

  @override
  String toString() =>
      'EditOutcome(previous: ${previous?.id}, current: ${current?.id})';
}

/// Element-wise list equality for the hand-written `==` implementations.
bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
