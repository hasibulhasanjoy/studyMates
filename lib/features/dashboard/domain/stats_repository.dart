import '../../../core/filters/domain/session_filter.dart';
import 'stats_range.dart';
import 'stats_session.dart';

/// Read access to the sessions behind the dashboard (functional spec §12).
///
/// Implementations only ever look at COMPLETED sessions: an active session
/// must never leak into a dashboard or lifetime number.
abstract interface class StatsRepository {
  /// Watches the COMPLETED sessions whose `started_at` lies in [window] and
  /// matches [criteria] (ticket T-33).
  ///
  /// The stream is reactive: it re-emits after any change to the sessions,
  /// their segments, their plans or their subjects, so an edit or delete in
  /// the Log updates the dashboard with no manual refresh.
  ///
  /// Sessions are ordered by `started_at` ascending, then id; each session's
  /// segments are ordered by `start_at`. A session with no stored segment
  /// rows is still returned, with an empty segment list.
  ///
  /// [criteria] defaults to unfiltered, so existing callers are unaffected;
  /// a plan/subject filter can only narrow the window, never replace it.
  ///
  /// Throws [ArgumentError] when the window is empty (`endMs <= startMs`).
  Stream<List<StatsSession>> watchCompletedSessions(
    StatsRangeWindow window, {
    SessionCriteria criteria = SessionCriteria.none,
  });

  /// Watches every COMPLETED session, unbounded (ticket T-32 lifetime totals).
  ///
  /// Lifetime totals are the one read that intentionally has no range; the
  /// dashboard's range queries remain bounded. Ordering and reactivity match
  /// [watchCompletedSessions].
  Stream<List<StatsSession>> watchAllCompleted();

  /// Watches at most [limit] newest COMPLETED sessions of [subjectId]
  /// (ticket T-32 recent sessions), newest first.
  ///
  /// Used by Subject Detail, so it must not read the subject's whole history.
  /// The stream is reactive exactly like [watchCompletedSessions].
  Stream<List<StatsSession>> watchRecentCompletedForSubject(
    String subjectId, {
    int limit = 10,
  });
}