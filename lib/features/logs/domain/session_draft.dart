import 'package:studymates/core/id/new_id.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

import 'edit_models.dart';

/// One editable segment of a [SessionDraft] (ticket T-21, decision D1).
///
/// [key] is a stable identity for the UI list. For a segment loaded from
/// storage it is the stored segment id; for a new segment it is a fresh
/// UUID v4. It is never a stored column of its own, but passing it back to
/// the repository as the segment id keeps existing rows stable.
///
/// All instants are UTC epoch milliseconds. The values may carry seconds and
/// milliseconds when they came from the timer; edits made through the
/// pickers are minute-precision (A10).
final class DraftSegment {
  /// Creates a draft segment.
  const DraftSegment({
    required this.key,
    required this.startMs,
    required this.endMs,
  });

  /// Stable identity for the UI (stored id or a new UUID v4).
  final String key;

  /// UTC epoch milliseconds.
  final int startMs;

  /// UTC epoch milliseconds.
  final int endMs;

  /// Length of this segment; may be zero or negative while the user edits.
  int get durationMs => endMs - startMs;

  /// Returns a copy with the given fields replaced.
  DraftSegment copyWith({int? startMs, int? endMs}) {
    return DraftSegment(
      key: key,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DraftSegment &&
      key == other.key &&
      startMs == other.startMs &&
      endMs == other.endMs;

  @override
  int get hashCode => Object.hash(key, startMs, endMs);

  @override
  String toString() => 'DraftSegment($key: $startMs -> $endMs)';
}

/// The immutable, editable model of one session (ticket T-21, decision D1).
///
/// Segment operations always return a new draft whose segments are sorted by
/// start time (decision D5); the receiver is never modified. Pure Dart: no
/// Flutter, no clock and no database.
final class SessionDraft {
  /// Creates a draft; [segments] is copied and sorted by start time.
  SessionDraft({
    required this.sessionId,
    required this.planId,
    this.subjectId,
    this.note,
    required List<DraftSegment> segments,
  }) : segments = _sorted(segments);

  /// Builds the draft of a stored session.
  ///
  /// An open last segment (RUNNING) uses [nowMs] as its end, so the draft is
  /// always made of closed segments; such a session is read-only anyway
  /// (decision D2). [nowMs] is required because the domain never reads the
  /// clock.
  factory SessionDraft.fromSession(Session session, {required int nowMs}) {
    return SessionDraft(
      sessionId: session.id,
      planId: session.planId,
      subjectId: session.subjectId,
      note: session.note,
      segments: <DraftSegment>[
        for (final Segment segment in session.segments)
          DraftSegment(
            key: segment.id,
            startMs: segment.startAt,
            endMs: segment.effectiveEnd(nowMs),
          ),
      ],
    );
  }

  /// Id of the session being edited.
  final String sessionId;

  /// Target plan id.
  final String planId;

  /// Target subject id, or null for "No subject".
  final String? subjectId;

  /// Raw note text (the repository trims it and maps blank to null).
  final String? note;

  /// Chronological segments; unmodifiable.
  final List<DraftSegment> segments;

  /// Returns a copy with the given fields replaced.
  ///
  /// [subjectId] and [note] accept an explicit null.
  SessionDraft copyWith({
    String? planId,
    Object? subjectId = _unset,
    Object? note = _unset,
    List<DraftSegment>? segments,
  }) {
    return SessionDraft(
      sessionId: sessionId,
      planId: planId ?? this.planId,
      subjectId: identical(subjectId, _unset)
          ? this.subjectId
          : subjectId as String?,
      note: identical(note, _unset) ? this.note : note as String?,
      segments: segments ?? this.segments,
    );
  }

  /// Total studied time: the sum of the segment lengths (I5).
  int get totalDurationMs {
    int total = 0;
    for (final DraftSegment segment in segments) {
      final int length = segment.durationMs;
      if (length > 0) total += length;
    }
    return total;
  }

  /// Start of the first segment, or null when there is none.
  int? get firstStartMs => segments.isEmpty ? null : segments.first.startMs;

  /// End of the last segment, or null when there is none.
  int? get lastEndMs => segments.isEmpty ? null : segments.last.endMs;

  /// Whether a segment may be removed (the last one never can, D6).
  bool get canRemoveSegment => segments.length > 1;

  /// Milliseconds between the end of `segments[index]` and the start of the
  /// next segment; 0 for the last one (or a negative gap, clamped to 0).
  int gapAfter(int index) {
    if (index < 0 || index >= segments.length - 1) return 0;
    final int gap = segments[index + 1].startMs - segments[index].endMs;
    return gap > 0 ? gap : 0;
  }

  /// Replaces the times of [key] and re-sorts (D5).
  ///
  /// Returns the same draft when [key] is unknown or the times are equal.
  SessionDraft updateSegment(String key, int startMs, int endMs) {
    final int index = _indexOf(key);
    if (index < 0) return this;
    final DraftSegment current = segments[index];
    if (current.startMs == startMs && current.endMs == endMs) return this;
    final List<DraftSegment> next = List<DraftSegment>.of(segments);
    next[index] = current.copyWith(startMs: startMs, endMs: endMs);
    return _withSegments(next);
  }

  /// Appends a segment with [key] (a fresh UUID v4 by default) and re-sorts.
  SessionDraft addSegment(int startMs, int endMs, {String? key}) {
    final List<DraftSegment> next = <DraftSegment>[
      ...segments,
      DraftSegment(key: key ?? newId(), startMs: startMs, endMs: endMs),
    ];
    return _withSegments(next);
  }

  /// Removes [key] and re-sorts; a no-op for the last remaining segment
  /// (D6) and for an unknown key.
  SessionDraft removeSegment(String key) {
    if (!canRemoveSegment) return this;
    final int index = _indexOf(key);
    if (index < 0) return this;
    final List<DraftSegment> next = List<DraftSegment>.of(segments)
      ..removeAt(index);
    return _withSegments(next);
  }

  /// Merges [key] with the next segment into one spanning this start to the
  /// next end (FR-EDT-11, decision D7).
  ///
  /// Returns the same draft when [key] is unknown or is the last segment.
  SessionDraft mergeWithNext(String key) {
    final int index = _indexOf(key);
    if (index < 0 || index >= segments.length - 1) return this;
    final DraftSegment first = segments[index];
    final DraftSegment second = segments[index + 1];
    final List<DraftSegment> next = List<DraftSegment>.of(segments);
    next[index] = DraftSegment(
      key: first.key,
      startMs: first.startMs,
      endMs: second.endMs,
    );
    next.removeAt(index + 1);
    return _withSegments(next);
  }

  /// Whether this draft differs from [original] (decisions D10, D12).
  ///
  /// Compares plan, subject, the trimmed note and the segment times in
  /// chronological order; segment keys are ignored.
  bool isDirtyAgainst(SessionDraft original) {
    if (planId != original.planId) return true;
    if (subjectId != original.subjectId) return true;
    if ((note ?? '').trim() != (original.note ?? '').trim()) return true;
    if (segments.length != original.segments.length) return true;
    for (int i = 0; i < segments.length; i++) {
      final DraftSegment a = segments[i];
      final DraftSegment b = original.segments[i];
      if (a.startMs != b.startMs || a.endMs != b.endMs) return true;
    }
    return false;
  }

  /// Conversion to the repository input of `saveEditedSession` (T-20).
  ///
  /// The segment key is passed as the segment id: stored ids are kept and a
  /// new segment keeps its fresh UUID. The note is passed raw; the rules trim
  /// it and map blank to null.
  SessionEditInput toInput() {
    return SessionEditInput(
      sessionId: sessionId,
      planId: planId,
      subjectId: subjectId,
      note: note,
      segments: <EditedSegment>[
        for (final DraftSegment segment in segments)
          EditedSegment(
            id: segment.key,
            startAt: segment.startMs,
            endAt: segment.endMs,
          ),
      ],
    );
  }

  SessionDraft _withSegments(List<DraftSegment> next) {
    return SessionDraft(
      sessionId: sessionId,
      planId: planId,
      subjectId: subjectId,
      note: note,
      segments: next,
    );
  }

  int _indexOf(String key) {
    for (int i = 0; i < segments.length; i++) {
      if (segments[i].key == key) return i;
    }
    return -1;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SessionDraft &&
        other.sessionId == sessionId &&
        other.planId == planId &&
        other.subjectId == subjectId &&
        other.note == note &&
        _listEquals(other.segments, segments);
  }

  @override
  int get hashCode {
    int hash = Object.hash(sessionId, planId, subjectId, note);
    for (final DraftSegment segment in segments) {
      hash = Object.hash(hash, segment);
    }
    return hash;
  }

  @override
  String toString() =>
      'SessionDraft($sessionId, $planId/$subjectId, ${segments.length} '
      'segments, note: $note)';

  static const Object _unset = Object();

  /// Copies [segments], sorts by start (then key for stable ordering) and
  /// makes the result unmodifiable.
  static List<DraftSegment> _sorted(List<DraftSegment> segments) {
    final List<DraftSegment> copy = List<DraftSegment>.of(segments)
      ..sort((DraftSegment a, DraftSegment b) {
        final int byStart = a.startMs.compareTo(b.startMs);
        return byStart != 0 ? byStart : a.key.compareTo(b.key);
      });
    return List<DraftSegment>.unmodifiable(copy);
  }
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
