import 'package:studymates/features/timer/domain/segment.dart';

/// Status of a study session (functional spec §7.1, §8.1).
enum SessionStatus { running, paused, completed }

/// Where a session came from (functional spec §7.1, §9).
enum SessionSource { timer, manual }

/// A study session: header fields plus its list of active segments
/// (functional spec §7.1, §7.2).
///
/// `endedAt == null` while the session is active (RUNNING or PAUSED).
/// [segments] is chronological and unmodifiable. All timestamps are UTC
/// epoch milliseconds. Never call `DateTime.now()` here; `now` is always a
/// parameter.
final class Session {
  /// Creates a session; [segments] is copied into an unmodifiable list.
  Session({
    required this.id,
    required this.projectId,
    required this.subjectId,
    required this.startedAt,
    required this.endedAt,
    required this.status,
    required this.source,
    required this.note,
    required this.needsReview,
    required this.createdAt,
    required this.updatedAt,
    required List<Segment> segments,
  }) : segments = List.unmodifiable(segments);

  final String id;
  final String projectId;
  final String? subjectId;

  /// UTC epoch ms; equals the start of the first segment (I4).
  final int startedAt;

  /// UTC epoch ms, or null while active (I4).
  final int? endedAt;

  final SessionStatus status;
  final SessionSource source;

  /// Max 280 chars is enforced later, not here.
  final String? note;

  final bool needsReview;
  final int createdAt;
  final int updatedAt;

  /// Chronological, unmodifiable.
  final List<Segment> segments;

  Session copyWith({
    String? id,
    String? projectId,
    Object? subjectId = _unset,
    int? startedAt,
    Object? endedAt = _unset,
    SessionStatus? status,
    SessionSource? source,
    Object? note = _unset,
    bool? needsReview,
    int? createdAt,
    int? updatedAt,
    List<Segment>? segments,
  }) {
    return Session(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      subjectId: identical(subjectId, _unset)
          ? this.subjectId
          : subjectId as String?,
      startedAt: startedAt ?? this.startedAt,
      endedAt: identical(endedAt, _unset) ? this.endedAt : endedAt as int?,
      status: status ?? this.status,
      source: source ?? this.source,
      note: identical(note, _unset) ? this.note : note as String?,
      needsReview: needsReview ?? this.needsReview,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      segments: segments ?? this.segments,
    );
  }

  static const Object _unset = Object();

  @override
  bool operator ==(Object other) {
    if (other is! Session) return false;
    if (identical(this, other)) return true;
    if (id != other.id ||
        projectId != other.projectId ||
        subjectId != other.subjectId ||
        startedAt != other.startedAt ||
        endedAt != other.endedAt ||
        status != other.status ||
        source != other.source ||
        note != other.note ||
        needsReview != other.needsReview ||
        createdAt != other.createdAt ||
        updatedAt != other.updatedAt ||
        segments.length != other.segments.length) {
      return false;
    }
    for (int i = 0; i < segments.length; i++) {
      if (segments[i] != other.segments[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode {
    // Deterministic fold over the segments (List.hashCode is identity-based,
    // but equal sessions must produce equal hash codes).
    int hash = Object.hash(
      id,
      projectId,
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
    for (final Segment segment in segments) {
      hash = Object.hash(hash, segment);
    }
    return hash;
  }

  @override
  String toString() =>
      'Session($id, ${status.name}, $startedAt -> ${endedAt ?? 'open'}, '
      '${segments.length} segments)';
}
