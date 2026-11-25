import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session_duration.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

import 'edit_models.dart';
import 'manual_session_draft.dart';

/// Pure validation and helpers for editing a completed session (ticket T-20).
///
/// This class never touches a database, a clock or Flutter. All instants are
/// UTC epoch milliseconds and `now` is always a parameter (D15).
abstract final class EditRules {
  /// Maximum note length in Unicode code points (D12).
  static const int maxNoteRunes = 280;

  /// Validates an edited segment list and derives the session header values.
  ///
  /// Checks run in this fixed order and the first failure wins (D8):
  ///
  /// 1. `E_NO_TIME` — an empty list.
  /// 2. `E_END_BEFORE_START` — any segment with `endAt <= startAt`.
  /// 3. `E_FUTURE` — any segment start or end after [nowMs] (equal is fine).
  /// 4. `E_SEGMENT_ORDER` — the list is unordered or two segments overlap;
  ///    touching segments (`next.startAt == previous.endAt`) are allowed.
  /// 5. `E_OVERLAP` — the whole range `[first.startAt, last.endAt)` overlaps
  ///    a range in [otherSessions]. Active ranges use `now` as their end.
  ///    The earliest conflicting range (smallest start) is returned.
  /// 6. `E_NOTE_TOO_LONG` — the trimmed note is longer than
  ///    [maxNoteRunes] code points.
  ///
  /// [otherSessions] must never include the session being edited.
  /// On success the note is normalized: trimmed, and null when blank (D12).
  static EditValidationResult validate({
    required List<EditedSegment> segments,
    required int nowMs,
    required List<OccupiedRange> otherSessions,
    String? note,
  }) {
    if (segments.isEmpty) {
      return const EditInvalid(ValidationCode.eNoTime);
    }

    for (final EditedSegment segment in segments) {
      if (segment.endAt <= segment.startAt) {
        return const EditInvalid(ValidationCode.eEndBeforeStart);
      }
    }

    for (final EditedSegment segment in segments) {
      if (segment.startAt > nowMs || segment.endAt > nowMs) {
        return const EditInvalid(ValidationCode.eFuture);
      }
    }

    for (int i = 1; i < segments.length; i++) {
      if (segments[i].startAt < segments[i - 1].endAt) {
        return const EditInvalid(ValidationCode.eSegmentOrder);
      }
    }

    final int startedAt = segments.first.startAt;
    final int endedAt = segments.last.endAt;

    OccupiedRange? conflict;
    for (final OccupiedRange other in otherSessions) {
      final int otherEnd = other.endedAt ?? nowMs;
      final bool overlaps = startedAt < otherEnd && other.startedAt < endedAt;
      if (!overlaps) continue;
      if (conflict == null ||
          other.startedAt < conflict.startedAt ||
          (other.startedAt == conflict.startedAt &&
              other.sessionId.compareTo(conflict.sessionId) < 0)) {
        conflict = other;
      }
    }
    if (conflict != null) {
      return EditInvalid(ValidationCode.eOverlap, conflict: conflict);
    }

    final String? normalizedNote = _normalizeNote(note);
    if (normalizedNote != null &&
        normalizedNote.runes.length > maxNoteRunes) {
      return const EditInvalid(ValidationCode.eNoteTooLong);
    }

    final List<Segment> timerSegments = <Segment>[
      for (final EditedSegment segment in segments)
        Segment(
          id: segment.id ?? '',
          startAt: segment.startAt,
          endAt: segment.endAt,
        ),
    ];
    final int durationMs = sessionDuration(
      timerSegments,
      nowMs,
    ).inMilliseconds;

    return EditValid(
      segments: segments,
      startedAt: startedAt,
      endedAt: endedAt,
      durationMs: durationMs,
      note: normalizedNote,
    );
  }

  /// Validates a manually added session (ticket T-22, FR-EDT-3).
  ///
  /// Wraps [validate] with the single segment of [draft], so the manual flow
  /// reuses the same rules and never duplicates them. [draft] is normalized
  /// first (minute precision, trimmed note). [otherSessions] must contain every
  /// other stored range; an active session is `OccupiedRange(endedAt: null)`
  /// and occupies `[startedAt, nowMs]` (I6).
  ///
  /// Returns the usual [EditValidationResult]: [EditValid] with exactly one
  /// segment, or [EditInvalid] with the first failing code (and the conflicting
  /// range for `E_OVERLAP`).
  static EditValidationResult validateManualSession({
    required ManualSessionDraft draft,
    required int nowMs,
    required List<OccupiedRange> otherSessions,
  }) {
    final ManualSessionDraft normalized = draft.normalized();
    return validate(
      segments: <EditedSegment>[
        EditedSegment(
          startAt: normalized.startMs,
          endAt: normalized.endMs,
        ),
      ],
      nowMs: nowMs,
      otherSessions: otherSessions,
      note: normalized.note,
    );
  }

  /// Merges `segments[index]` and `segments[index + 1]` into one segment
  /// spanning `[a.startAt, b.endAt]` and keeps `a.id` (FR-EDT-11).
  ///
  /// The pause between the two segments becomes studied time. The input list
  /// is not modified; a new list is returned.
  ///
  /// Throws [ArgumentError] when there are fewer than two segments or [index]
  /// is not the first of a pair; the UI must not offer the action then.
  static List<EditedSegment> mergeAdjacent(
    List<EditedSegment> segments,
    int index,
  ) {
    if (segments.length < 2) {
      throw ArgumentError.value(
        segments.length,
        'segments',
        'At least two segments are required to merge a pause.',
      );
    }
    if (index < 0 || index >= segments.length - 1) {
      throw ArgumentError.value(
        index,
        'index',
        'Must address the first segment of a pair.',
      );
    }

    final EditedSegment first = segments[index];
    final EditedSegment second = segments[index + 1];
    return <EditedSegment>[
      ...segments.take(index),
      EditedSegment(
        id: first.id,
        startAt: first.startAt,
        endAt: second.endAt,
      ),
      ...segments.skip(index + 2),
    ];
  }

  /// Trims [raw] and maps an empty result to null (D12).
  static String? _normalizeNote(String? raw) {
    if (raw == null) return null;
    final String trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
