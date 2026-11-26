import '../../../core/filters/domain/session_filter.dart';
import 'log_session_item.dart';

/// One page of the Log list.
final class LogPage {
  /// Creates a page; [items] is copied into an unmodifiable list.
  LogPage({required List<LogSessionItem> items, required this.hasMore})
    : items = List.unmodifiable(items);

  /// The rows, ordered newest first, including the lookahead row when
  /// [hasMore] is true (decision D11). The lookahead row is never displayed
  /// because the grouper drops the oldest, possibly incomplete, day group.
  final List<LogSessionItem> items;

  /// True when more rows exist behind this page.
  final bool hasMore;

  @override
  String toString() => 'LogPage(${items.length} items, hasMore: $hasMore)';
}

/// Reads the study log for the Log screen (ticket T-19).
///
/// Implementations are reactive: the stream re-emits whenever the session,
/// segment, plan or subject data changes, so a rename is visible without a
/// manual refresh (decision D15).
abstract interface class LogRepository {
  /// Watches the first [limit] rows matching [criteria], newest first.
  ///
  /// Fetches `limit + 1` matching rows so the page can report
  /// [LogPage.hasMore] without a count query (decision D11), also when a
  /// filter is active (decision D12). [criteria] defaults to unfiltered, so
  /// existing callers are unaffected.
  Stream<LogPage> watchLogPage({
    required int limit,
    SessionCriteria criteria = SessionCriteria.none,
  });

  /// Reads one session by id with its segments, plan and subject.
  ///
  /// Unlike the edit repository's snapshot, this also returns ACTIVE
  /// (RUNNING/PAUSED) sessions, because the Session Detail screen must show
  /// them read-only (ticket T-21, decision D2). Returns null when [sessionId]
  /// does not exist.
  Future<LogSessionItem?> getSession(String sessionId);
}
