import 'stats_range.dart';
import 'stats_session.dart';

/// Read access to the sessions behind the dashboard (functional spec §12).
///
/// Implementations only ever look at COMPLETED sessions inside the requested
/// window: an active session must never leak into a dashboard number.
abstract interface class StatsRepository {
  /// Watches the COMPLETED sessions whose `started_at` lies in [window].
  ///
  /// The stream is reactive: it re-emits after any change to the sessions,
  /// their segments, their plans or their subjects, so an edit or delete in
  /// the Log updates the dashboard with no manual refresh.
  ///
  /// Sessions are ordered by `started_at` ascending, then id; each session's
  /// segments are ordered by `start_at`. A session with no stored segment
  /// rows is still returned, with an empty segment list.
  ///
  /// Throws [ArgumentError] when the window is empty (`endMs <= startMs`).
  Stream<List<StatsSession>> watchCompletedSessions(StatsRangeWindow window);
}
