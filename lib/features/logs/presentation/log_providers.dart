import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/domain/time/zone_rules.dart';
import '../../../core/filters/domain/session_filter.dart';
import '../../../core/filters/presentation/resolved_filter_provider.dart';
import '../../../core/filters/presentation/session_filter_notifier.dart';
import '../../settings/presentation/settings_providers.dart';
import '../../timer/presentation/providers/today_providers.dart';
import '../data/drift_log_repository.dart';
import '../domain/log_grouper.dart';
import '../domain/log_repository.dart';

/// Builds the Drift-backed log repository (overridable in tests).
LogRepository buildLogRepository(AppDatabase db) => DriftLogRepository(db);

/// The [LogRepository] behind the Log screen.
///
/// Override this in tests with a fake; production uses [buildLogRepository]
/// over the app database.
final logRepositoryProvider = Provider<LogRepository>((ref) {
  return buildLogRepository(ref.watch(appDatabaseProvider));
});

/// How many rows one Log page loads (decision D11).
const int kLogPageSize = 50;

/// The number of rows currently requested from the repository.
///
/// Starts at [kLogPageSize]; [LogLimitNotifier.loadMore] grows it by one page.
final logLimitProvider = NotifierProvider<LogLimitNotifier, int>(
  LogLimitNotifier.new,
);

/// Grows the requested row count for lazy loading, one page at a time.
final class LogLimitNotifier extends Notifier<int> {
  int? _pendingLimit;

  @override
  int build() => kLogPageSize;

  /// The limit requested by [loadMore] that has not produced a page yet.
  int? get pendingLimit => _pendingLimit;

  /// Requests one more page; ignored while a previous request is in flight
  /// so a fast scroll cannot pile up identical queries.
  void loadMore() {
    if (_pendingLimit != null) return;
    final int next = state + kLogPageSize;
    _pendingLimit = next;
    state = next;
  }

  /// Marks the in-flight request as answered; called by [logPageProvider]
  /// for the first page that arrives.
  void pageLoaded(int limit) {
    if (limit == _pendingLimit) _pendingLimit = null;
  }

  /// Returns to the first page when the filter changes.
  ///
  /// The in-flight marker is cleared too: a page requested for the previous
  /// filter must not block the new filter's first page.
  void reset() {
    _pendingLimit = null;
    state = kLogPageSize;
  }
}

/// The current page of log rows, re-emitting when the data changes.
///
/// Listens to [logLimitProvider] so a bigger page is requested when the user
/// scrolls near the end; the limit notifier is told when the page arrives so
/// the next [LogLimitNotifier.loadMore] is not ignored.
final logPageProvider = StreamProvider.autoDispose<LogPage>((ref) {
  final int limit = ref.watch(logLimitProvider);
  final SessionCriteria criteria = ref.watch(
    resolvedFilterProvider(
      FilterTarget.log,
    ).select((ResolvedFilter resolved) => resolved.criteria),
  );
  final LogRepository repository = ref.watch(logRepositoryProvider);
  final LogLimitNotifier limits = ref.read(logLimitProvider.notifier);

  // The transformer clears the in-flight marker on data *and* on error
  // without swallowing the error: the screen must still show its retry
  // state (decision D14).
  return repository
      .watchLogPage(limit: limit, criteria: criteria)
      .transform(
        StreamTransformer<LogPage, LogPage>.fromHandlers(
          handleData: (LogPage page, EventSink<LogPage> sink) {
            limits.pageLoaded(limit);
            sink.add(page);
          },
          handleError:
              (Object error, StackTrace stackTrace, EventSink<LogPage> sink) {
                limits.pageLoaded(limit);
                sink.addError(error, stackTrace);
              },
        ),
      );
});

/// What the Log screen renders: day groups plus paging state.
final class LogViewState {
  /// Creates the state for [groups]. The list is copied unmodifiable.
  LogViewState({
    required List<LogDayGroup> groups,
    required this.hasMore,
    required this.needsMoreToFill,
  }) : groups = List.unmodifiable(groups);

  /// Day groups, newest day first.
  final List<LogDayGroup> groups;

  /// True when the repository has more rows behind the loaded ones.
  final bool hasMore;

  /// True when a page arrived but grouping dropped every day (two adjacent
  /// days share the page boundary): the screen must load the next page
  /// instead of showing an empty state (decision D11).
  final bool needsMoreToFill;

  @override
  String toString() =>
      'LogViewState(${groups.length} groups, hasMore: $hasMore, '
      'needsMoreToFill: $needsMoreToFill)';
}

/// Groups the loaded page by study day for the Log screen.
///
/// Grouping happens at read time from the current day-start setting and zone
/// (decision D16), so changing the setting re-buckets the same rows without a
/// new query. While a bigger page loads, the previous groups stay visible
/// (decision D14): the screen never flashes a spinner mid-list.
final logViewProvider = Provider.autoDispose<AsyncValue<LogViewState>>((ref) {
  final AsyncValue<LogPage> page = ref.watch(logPageProvider);
  final int dayStartMinutes = ref.watch(dayStartMinutesProvider);
  final ZoneRules zone = ref.watch(zoneRulesProvider);

  LogViewState stateOf(LogPage loaded) {
    final List<LogDayGroup> groups = LogGrouper.group(
      loaded.items,
      dayStartMinutes: dayStartMinutes,
      zone: zone,
      hasMore: loaded.hasMore,
    );
    return LogViewState(
      groups: groups,
      hasMore: loaded.hasMore,
      needsMoreToFill: loaded.hasMore && groups.isEmpty,
    );
  }

  // `hasValue` (not `asData`) keeps the previous page visible while a bigger
  // limit loads: a refreshing stream provider is `AsyncLoading` with a value.
  final LogPage? loaded = page.hasValue ? page.value : null;
  if (loaded != null) return AsyncData<LogViewState>(stateOf(loaded));

  return page.when(
    data: (LogPage data) => AsyncData<LogViewState>(stateOf(data)),
    error: (Object error, StackTrace stackTrace) =>
        AsyncError<LogViewState>(error, stackTrace),
    loading: () => const AsyncLoading<LogViewState>(),
  );
});
