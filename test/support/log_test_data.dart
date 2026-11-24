/// Builders for Log tests (ticket T-19).
///
/// Every builder takes local [DateTime]s so the test data does not depend on
/// the machine's time zone: the values are handed to the production code as
/// epoch milliseconds exactly like stored rows.
library;

import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

/// Default plan color (Indigo, UI spec §2.2) as an ARGB int.
const int kTestPlanColor = 0xFF5B5BD6;

/// Builds one segment from local [DateTime]s; a null [end] is open.
Segment testSegment(String id, DateTime start, DateTime? end) {
  return Segment(
    id: id,
    startAt: start.millisecondsSinceEpoch,
    endAt: end?.millisecondsSinceEpoch,
  );
}

/// Builds a session from already-built [segments].
///
/// [startedAt] defaults to the first segment's start (I4).
Session testSession({
  required String id,
  required List<Segment> segments,
  DateTime? startedAt,
  DateTime? endedAt,
  SessionStatus status = SessionStatus.completed,
  SessionSource source = SessionSource.timer,
  bool needsReview = false,
  String planId = 'plan-1',
  String? subjectId = 'subject-1',
}) {
  final int startAtMs =
      startedAt?.millisecondsSinceEpoch ??
      (segments.isEmpty
          ? DateTime(2026, 11, 10, 8).millisecondsSinceEpoch
          : segments.first.startAt);
  return Session(
    id: id,
    planId: planId,
    subjectId: subjectId,
    startedAt: startAtMs,
    endedAt: endedAt?.millisecondsSinceEpoch,
    status: status,
    source: source,
    note: null,
    needsReview: needsReview,
    createdAt: startAtMs,
    updatedAt: startAtMs,
    segments: segments,
  );
}

/// Builds a log row around [session].
LogSessionItem testItem({
  required Session session,
  String planName = 'BCS',
  int planColorArgb = kTestPlanColor,
  String? subjectName = 'English',
  int? subjectColorArgb,
}) {
  return LogSessionItem(
    session: session,
    planName: planName,
    planColorArgb: planColorArgb,
    subjectName: subjectName,
    subjectColorArgb: subjectColorArgb,
  );
}

/// A completed item with one closed segment `[start, end)`.
LogSessionItem testCompletedItem({
  required String id,
  required DateTime start,
  required DateTime end,
  String planName = 'BCS',
  int planColorArgb = kTestPlanColor,
  String? subjectName = 'English',
  int? subjectColorArgb,
  bool needsReview = false,
  SessionSource source = SessionSource.timer,
  String planId = 'plan-1',
}) {
  return testItem(
    session: testSession(
      id: id,
      segments: [testSegment('$id-1', start, end)],
      endedAt: end,
      source: source,
      needsReview: needsReview,
      planId: planId,
    ),
    planName: planName,
    planColorArgb: planColorArgb,
    subjectName: subjectName,
    subjectColorArgb: subjectColorArgb,
  );
}

/// A still-running item: one open segment that started at [start].
LogSessionItem testRunningItem({
  required String id,
  required DateTime start,
  String planName = 'BCS',
  int planColorArgb = kTestPlanColor,
  String? subjectName = 'English',
  bool needsReview = false,
}) {
  return testItem(
    session: testSession(
      id: id,
      segments: [testSegment('$id-1', start, null)],
      status: SessionStatus.running,
      needsReview: needsReview,
    ),
    planName: planName,
    planColorArgb: planColorArgb,
    subjectName: subjectName,
  );
}
