import 'package:intl/intl.dart';
import 'package:studymate/core/domain/time/zone_rules.dart';
import 'package:studymate/features/timer/domain/validation_error.dart';

import 'edit_models.dart';
import 'edit_rules.dart';
import 'session_draft.dart';

/// One problem with a [SessionDraft] (ticket T-21, decision D9).
///
/// [code] and [message] come from [ValidationCode], so the copy is exactly
/// the spec §15 text. [segmentKey] is set for a segment-level issue (the
/// message is shown under that row) and null for a session-level issue (the
/// message is shown in the error card above the segment list).
final class DraftIssue {
  /// Creates a draft issue.
  const DraftIssue({
    required this.code,
    required this.message,
    this.segmentKey,
  });

  /// The spec code, e.g. `E_OVERLAP`.
  final String code;

  /// The exact user-facing message.
  final String message;

  /// The segment this issue belongs to, or null for a session-level issue.
  final String? segmentKey;

  /// Whether this issue concerns the whole session rather than one row.
  bool get isSessionLevel => segmentKey == null;

  @override
  bool operator ==(Object other) =>
      other is DraftIssue &&
      code == other.code &&
      message == other.message &&
      segmentKey == other.segmentKey;

  @override
  int get hashCode => Object.hash(code, message, segmentKey);

  @override
  String toString() => 'DraftIssue($code, $segmentKey, "$message")';
}

/// Validates [draft] synchronously with the T-05/T-20 rules (decision D8).
///
/// Segment-level checks run per row so every bad row gets its own message.
/// The whole list is then passed through [EditRules] for the cross-segment
/// checks (overlap/order, no time, note length). Overlap with *other*
/// sessions is asynchronous and added by the controller.
List<DraftIssue> validateDraft({
  required SessionDraft draft,
  required int nowMs,
}) {
  final List<DraftIssue> issues = <DraftIssue>[];
  if (draft.segments.isEmpty) {
    issues.add(_sessionIssue(ValidationCode.eNoTime));
    return issues;
  }

  for (final DraftSegment segment in draft.segments) {
    final EditValidationResult result = EditRules.validate(
      segments: <EditedSegment>[
        EditedSegment(
          id: segment.key,
          startAt: segment.startMs,
          endAt: segment.endMs,
        ),
      ],
      nowMs: nowMs,
      otherSessions: const <OccupiedRange>[],
    );
    if (result is EditInvalid) {
      issues.add(
        DraftIssue(
          code: result.code.code,
          message: result.code.template,
          segmentKey: segment.key,
        ),
      );
    }
  }

  final EditValidationResult listResult = EditRules.validate(
    segments: <EditedSegment>[
      for (final DraftSegment segment in draft.segments)
        EditedSegment(
          id: segment.key,
          startAt: segment.startMs,
          endAt: segment.endMs,
        ),
    ],
    nowMs: nowMs,
    otherSessions: const <OccupiedRange>[],
    note: draft.note,
  );
  if (listResult is EditInvalid) {
    switch (listResult.code) {
      case ValidationCode.eSegmentOrder:
        final String? key = _firstOverlappingKey(draft);
        if (key != null) {
          issues.add(
            DraftIssue(
              code: listResult.code.code,
              message: listResult.code.template,
              segmentKey: key,
            ),
          );
        }
      case ValidationCode.eNoteTooLong:
        issues.add(_sessionIssue(listResult.code));
      case ValidationCode.eNoTime:
      case ValidationCode.eEndBeforeStart:
      case ValidationCode.eFuture:
      case ValidationCode.eOverlap:
      case ValidationCode.eActiveExists:
      case ValidationCode.eNameEmpty:
      case ValidationCode.eNameTaken:
      case ValidationCode.eHasSessions:
      case ValidationCode.eDefaultPlan:
      case ValidationCode.ePlanArchived:
      case ValidationCode.eSubjectArchived:
      case ValidationCode.eNotFound:
      case ValidationCode.eSessionNotCompleted:
      case ValidationCode.eSubjectPlanMismatch:
      case ValidationCode.eSessionNotActive:
        // Already reported per segment, or impossible in a draft.
        break;
    }
  }

  return issues;
}

/// Builds the session-level `E_OVERLAP` issue for a conflicting range.
///
/// Fills `{date}`, `{start}` and `{end}` exactly like the timer's overlap
/// validator, using [zone] for the wall-clock display.
DraftIssue buildOverlapIssue(
  OccupiedRange conflict, {
  required int nowMs,
  required ZoneRules zone,
}) {
  final DateTime startWall = zone.toWallClock(conflict.startedAt);
  final DateTime endWall = zone.toWallClock(conflict.endedAt ?? nowMs);
  final DateFormat dateFormat = DateFormat('EEE d MMM');
  final DateFormat timeFormat = DateFormat('h:mm a');
  final String message = ValidationCode.eOverlap.template
      .replaceFirst('{date}', dateFormat.format(startWall))
      .replaceFirst('{start}', timeFormat.format(startWall))
      .replaceFirst('{end}', timeFormat.format(endWall));
  return DraftIssue(code: ValidationCode.eOverlap.code, message: message);
}

DraftIssue _sessionIssue(ValidationCode code) =>
    DraftIssue(code: code.code, message: code.template);

/// The key of the first segment that starts before the previous one ends.
String? _firstOverlappingKey(SessionDraft draft) {
  for (int i = 1; i < draft.segments.length; i++) {
    if (draft.segments[i].startMs < draft.segments[i - 1].endMs) {
      return draft.segments[i].key;
    }
  }
  return null;
}
