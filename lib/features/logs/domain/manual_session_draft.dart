import 'package:studymates/core/time/minute_precision.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';

/// The user's input for a manually added study session (ticket T-22).
///
/// A manual session is a COMPLETED session with source MANUAL and exactly one
/// segment `[startMs, endMs]` (functional spec FR-EDT-3). This value object
/// holds only what the user typed or picked; the repository derives
/// `started_at`, `ended_at` and the duration from the segment (I4, I5).
///
/// Pure Dart: no Flutter, no clock and no database. All instants are UTC epoch
/// milliseconds.
final class ManualSessionDraft {
  /// Creates a draft.
  const ManualSessionDraft({
    required this.planId,
    this.subjectId,
    required this.startMs,
    required this.endMs,
    this.note,
  });

  /// The chosen plan id (always set).
  final String planId;

  /// The chosen subject id, or null for "No subject" (FR-SUB-5).
  final String? subjectId;

  /// UTC epoch milliseconds.
  final int startMs;

  /// UTC epoch milliseconds.
  final int endMs;

  /// Raw note text; the repository trims it and maps blank to null.
  final String? note;

  /// Length of the single segment; may be zero or negative before validation.
  int get durationMs => endMs - startMs;

  /// Returns a copy with the given fields replaced.
  ///
  /// `subjectId` and `note` accept an explicit null to clear them.
  ManualSessionDraft copyWith({
    String? planId,
    Object? subjectId = _unset,
    int? startMs,
    int? endMs,
    Object? note = _unset,
  }) {
    return ManualSessionDraft(
      planId: planId ?? this.planId,
      subjectId: identical(subjectId, _unset)
          ? this.subjectId
          : subjectId as String?,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
      note: identical(note, _unset) ? this.note : note as String?,
    );
  }

  /// Applies minute precision (A10) and normalizes the note.
  ///
  /// Start and end are floored to the minute; the note is trimmed and an
  /// empty result becomes null.
  ManualSessionDraft normalized() {
    final String? trimmed = note?.trim();
    return ManualSessionDraft(
      planId: planId,
      subjectId: subjectId,
      startMs: floorToMinuteMs(startMs),
      endMs: floorToMinuteMs(endMs),
      note: trimmed == null || trimmed.isEmpty ? null : trimmed,
    );
  }

  /// The defaults when the Add session screen opens (decision 6).
  ///
  /// End is [nowMs] floored to the minute, start is 30 minutes earlier.
  /// [lastPlan] is used when it exists and is not archived, otherwise
  /// [defaultPlan]. [lastSubject] is used only when it is not archived and
  /// belongs to the chosen plan; otherwise the session has no subject.
  ///
  /// This method never reads the clock or the database: pass null for a
  /// missing last plan or subject.
  static ManualSessionDraft defaults({
    required int nowMs,
    required Plan defaultPlan,
    Plan? lastPlan,
    Subject? lastSubject,
  }) {
    final Plan plan = lastPlan != null && !lastPlan.isArchived
        ? lastPlan
        : defaultPlan;
    final Subject? subject =
        lastSubject != null &&
            !lastSubject.isArchived &&
            lastSubject.planId == plan.id
        ? lastSubject
        : null;
    final int endMs = floorToMinuteMs(nowMs);
    return ManualSessionDraft(
      planId: plan.id,
      subjectId: subject?.id,
      startMs: endMs - Duration.millisecondsPerMinute * 30,
      endMs: endMs,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ManualSessionDraft &&
      planId == other.planId &&
      subjectId == other.subjectId &&
      startMs == other.startMs &&
      endMs == other.endMs &&
      note == other.note;

  @override
  int get hashCode => Object.hash(planId, subjectId, startMs, endMs, note);

  @override
  String toString() =>
      'ManualSessionDraft($planId, $subjectId, $startMs -> $endMs, $note)';
}

const Object _unset = Object();
