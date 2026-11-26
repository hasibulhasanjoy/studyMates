import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/time/date_only.dart';
import '../../../core/domain/time/zone_rules.dart';
import '../../../core/filters/domain/session_filter.dart';
import '../../../core/filters/presentation/filtered_empty_state.dart';
import '../../../core/filters/presentation/resolved_filter_provider.dart';
import '../../../core/filters/presentation/session_filter_bar.dart';
import '../../../core/filters/presentation/session_filter_notifier.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/settings_action.dart';
import '../../timer/presentation/providers/today_providers.dart';
import '../domain/log_grouper.dart';
import '../domain/log_session_item.dart';
import 'log_formatters.dart';
import 'log_providers.dart';
import 'widgets/log_day_header.dart';
import 'widgets/log_empty_state.dart';
import 'widgets/log_session_row.dart';

/// Friendly message when the log cannot be read.
const String kLogErrorText = 'Couldn\'t load your log.';

/// Retry button label of the log error state.
const String kLogRetryLabel = 'Try again';

/// Confirmation shown after a manual session is saved (ticket T-22).
const String kSessionAddedMessage = 'Session added';

/// One entry of the flattened Log list: either a day header or a session row.
sealed class _LogEntry {
  const _LogEntry();
}

final class _DayEntry extends _LogEntry {
  const _DayEntry(this.group);
  final LogDayGroup group;
}

final class _SessionEntry extends _LogEntry {
  const _SessionEntry(this.item);
  final LogSessionItem item;
}

/// The Log tab: every session, grouped by study day, newest day first.
///
/// Rows load lazily (T-19 task 5): the first page holds [kLogPageSize] rows and
/// scrolling near the end asks [LogLimitNotifier] for one more page. The filter
/// bar (T-33) narrows the query by plan, subject and date range; changing it
/// returns to the first page. The pending banner arrives in T-24.
class LogScreen extends ConsumerStatefulWidget {
  /// Creates the Log screen.
  const LogScreen({super.key});

  @override
  ConsumerState<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends ConsumerState<LogScreen> {
  final ScrollController _scrollController = ScrollController();

  /// True while a fill-in request is waiting for the next frame.
  bool _fillScheduled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  /// Requests the next page once the user is close to the end of the list.
  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter > kLogLoadMoreThreshold) return;
    final LogViewState? view = ref.read(logViewProvider).value;
    if (view == null || !view.hasMore) return;
    ref.read(logLimitProvider.notifier).loadMore();
  }

  /// Loads another page when grouping dropped every day of the current page,
  /// so the screen never shows the empty state between two adjacent days.
  ///
  /// At most one request is scheduled per frame; the limit notifier ignores
  /// extra requests while a page is already in flight (decision D11).
  void _scheduleFill() {
    if (_fillScheduled) return;
    _fillScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fillScheduled = false;
      if (!mounted) return;
      ref.read(logLimitProvider.notifier).loadMore();
    });
  }

  Future<void> _openNewSession() async {
    final bool? saved = await context.push<bool>(AppRoutes.sessionNew);
    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(kSessionAddedMessage)));
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<LogViewState> asyncView = ref.watch(logViewProvider);
    final ZoneRules zone = ref.watch(zoneRulesProvider);
    final DateOnly today = ref.watch(currentStudyDayWindowProvider).date;
    final ResolvedFilter filter = ref.watch(
      resolvedFilterProvider(FilterTarget.log),
    );

    ref.listen<SessionCriteria>(
      resolvedFilterProvider(
        FilterTarget.log,
      ).select((ResolvedFilter resolved) => resolved.criteria),
      (SessionCriteria? previous, SessionCriteria next) {
        if (previous == next) return;
        ref.read(logLimitProvider.notifier).reset();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scrollController.hasClients) return;
          _scrollController.jumpTo(0);
        });
      },
    );

    if (asyncView.value?.needsMoreToFill ?? false) _scheduleFill();

    return Scaffold(
      appBar: AppBar(
        title: Text('Log', style: theme.textTheme.headlineSmall),
        centerTitle: false,
        actions: const <Widget>[SettingsAction()],
      ),
      body: Column(
        children: <Widget>[
          const SessionFilterBar(
            target: FilterTarget.log,
            showDateRange: true,
          ),
          Expanded(child: _body(asyncView, zone, today, filter)),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openNewSession,
        tooltip: 'Add session manually',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _body(
    AsyncValue<LogViewState> asyncView,
    ZoneRules zone,
    DateOnly today,
    ResolvedFilter filter,
  ) {
    final LogViewState? view = asyncView.value;

    // A reload keeps the previous page visible; only the very first load and
    // the fill-in-between-days case show progress.
    if (view == null) {
      if (asyncView.hasError) {
        return _LogError(onRetry: () => ref.invalidate(logPageProvider));
      }
      return const Center(child: CircularProgressIndicator());
    }

    if (view.needsMoreToFill) {
      return const Center(child: CircularProgressIndicator());
    }

    if (view.groups.isEmpty) {
      if (filter.isFiltered) {
        return FilteredEmptyState(
          onClear: () => ref.read(logFilterProvider.notifier).clearAll(),
        );
      }
      return LogEmptyState(onAdd: _openNewSession);
    }

    final List<_LogEntry> entries = <_LogEntry>[
      for (final LogDayGroup group in view.groups) ...<_LogEntry>[
        _DayEntry(group),
        for (final LogSessionItem item in group.items) _SessionEntry(item),
      ],
    ];

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(
        kScreenPaddingH,
        0,
        kScreenPaddingH,
        kLogListBottomPadding,
      ),
      itemCount: entries.length,
      itemBuilder: (BuildContext context, int index) {
        final _LogEntry entry = entries[index];
        return switch (entry) {
          _DayEntry(:final LogDayGroup group) => LogDayHeader(
            label: formatDayHeader(group.studyDay, today),
            total: group.total,
          ),
          _SessionEntry(:final LogSessionItem item) => Padding(
            padding: const EdgeInsets.only(bottom: kLogRowGap),
            child: LogSessionRow(
              item: item,
              zone: zone,
              onTap: () => context.push(AppRoutes.sessionDetailPath(item.id)),
              onIncompleteTap: () =>
                  context.push(AppRoutes.setEndTimePath(item.id)),
            ),
          ),
        };
      },
    );
  }
}

class _LogError extends StatelessWidget {
  const _LogError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.error_outline,
              size: kSpace32,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: kSpace16),
            Text(
              kLogErrorText,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: kSpace24),
            FilledButton(onPressed: onRetry, child: const Text(kLogRetryLabel)),
          ],
        ),
      ),
    );
  }
}
