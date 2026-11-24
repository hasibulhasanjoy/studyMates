/// The active session as seen by the notification layer.
///
/// Holds the status, plan name, optional subject name and the stored
/// segments. Built by the timer repository (a single joined query) so the
/// notification code never touches Drift tables directly.
///
/// Pure Dart: no Flutter, no Riverpod, no database.

library;

import 'session.dart';
import 'segment.dart';

/// The active session as seen by the notification layer.
final class ActiveSessionView {
  const ActiveSessionView({
    required this.status,
    required this.planName,
    this.subjectName,
    required this.segments,
    this.hasSession = true,
  });

  /// RUNNING, PAUSED or COMPLETED (only RUNNING/PAUSED are ever passed in).
  final SessionStatus status;

  /// Display name of the session's plan.
  final String planName;

  /// Display name of the session's subject, or `null` when there is none.
  final String? subjectName;

  /// Chronological, unmodifiable list of segments.
  final List<Segment> segments;

  /// True when this view actually carries a session (false for the sentinel).
  final bool hasSession;

  bool get isRunning => status == SessionStatus.running;
  bool get isPaused => status == SessionStatus.paused;
}

/// Sentinel for "no active session".
final ActiveSessionView noActiveSession = ActiveSessionView(
  status: SessionStatus.completed,
  planName: '',
  segments: const [],
  hasSession: false,
);
