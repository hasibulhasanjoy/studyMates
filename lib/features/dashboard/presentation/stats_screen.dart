import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/time/date_only.dart';
import '../../../core/domain/time/zone_rules.dart';
import '../../../core/filters/presentation/filtered_empty_state.dart';
import '../../../core/filters/presentation/resolved_filter_provider.dart';
import '../../../core/filters/presentation/session_filter_bar.dart';
import '../../../core/filters/presentation/session_filter_notifier.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/settings_action.dart';
import '../../recovery/presentation/widgets/pending_session_banner.dart';
import '../../timer/presentation/providers/today_providers.dart';
import '../domain/day_detail.dart';
import '../domain/month_heatmap_data.dart';
import '../domain/stats_date_label.dart';
import '../domain/stats_range.dart';
import '../domain/stats_range_selection.dart';
import '../domain/stats_result.dart';
import '../domain/stats_summary.dart';
import '../domain/week_chart_data.dart';
import 'providers/day_detail_providers.dart';
import 'providers/month_heatmap_provider.dart';
import 'providers/stats_providers.dart';
import 'providers/stats_selection_provider.dart';
import 'widgets/stats_day_view.dart';
import 'widgets/stats_empty_state.dart';
import 'widgets/stats_mode_selector.dart';
import 'widgets/stats_month_view.dart';
import 'widgets/stats_range_navigator.dart';
import 'widgets/stats_week_view.dart';

/// App bar title of the Stats tab.
const String kStatsTitle = 'Stats';

/// Error copy when the Stats stream fails.
const String kStatsErrorText = 'Couldn\'t load your stats.';

/// Retry button label of the Stats error state.
const String kStatsRetryLabel = 'Try again';

String _dayDetailPath(DateTime date) =>
    AppRoutes.dayDetailPath(dayDetailDateKey(date));

/// The Stats tab (ticket T-28).
///
/// Owns only composition and navigation: the range selection lives in
/// [statsSelectionProvider] and all numbers come from [statsViewModelProvider],
/// which is reactive to sessions, plans, settings and the day rollover. The
/// selector and arrows stay usable while data loads or fails so the user can
/// move out of a broken range.
class StatsScreen extends ConsumerWidget {
  /// Creates the Stats screen.
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<StatsViewModel> async = ref.watch(statsViewModelProvider);
    final StatsSelection selection = ref.watch(effectiveStatsSelectionProvider);
    final DateOnly today = ref.watch(todayStudyDayProvider);
    final WeekChartData? weekChart = ref.watch(weekChartDataProvider);
    final MonthHeatmapData? monthHeatmap = ref
        .watch(monthHeatmapProvider)
        .value;
    final ZoneRules zone = ref.watch(zoneRulesProvider);
    final DayDetail? dayDetail = selection.kind == StatsRangeKind.day
        ? ref
              .watch(
                dayDetailProvider(selection.selectedDate.toString()),
              )
              .value
        : null;
    final ResolvedFilter filter = ref.watch(
      resolvedFilterProvider(FilterTarget.stats),
    );
    final StatsViewModel? viewModel = async.value;

    final String label = viewModel?.label ?? statsDateLabel(selection, today);
    final bool canGoNext = viewModel?.canGoNext ?? selection.canGoNext(today);
    final bool isRefreshing = viewModel?.isRefreshing ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(kStatsTitle, style: theme.textTheme.headlineSmall),
        centerTitle: false,
        actions: const <Widget>[SettingsAction()],
      ),
      body: Column(
        children: <Widget>[
          const SessionFilterBar(target: FilterTarget.stats),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kScreenPaddingH,
              kSpace8,
              kScreenPaddingH,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const PendingSessionBannerSlot(),
                StatsModeSelector(
                  selected: selection.kind,
                  onChanged: (StatsRangeKind kind) =>
                      ref.read(statsSelectionProvider.notifier).setMode(kind),
                ),
                StatsRangeNavigator(
                  label: label,
                  canGoNext: canGoNext,
                  onPrevious: () =>
                      ref.read(statsSelectionProvider.notifier).previous(),
                  onNext: () =>
                      ref.read(statsSelectionProvider.notifier).next(),
                ),
                SizedBox(
                  height: kStatsRefreshBarHeight,
                  child: isRefreshing
                      ? const LinearProgressIndicator(
                          minHeight: kStatsRefreshBarHeight,
                        )
                      : null,
                ),
              ],
            ),
          ),
          Expanded(
            child: _content(
              context,
              ref,
              async,
              weekChart,
              monthHeatmap,
              dayDetail,
              zone,
              filter,
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<StatsViewModel> async,
    WeekChartData? weekChart,
    MonthHeatmapData? monthHeatmap,
    DayDetail? dayDetail,
    ZoneRules zone,
    ResolvedFilter filter,
  ) {
    final StatsViewModel? viewModel = async.value;
    if (viewModel == null) {
      if (async.hasError) {
        return _StatsError(onRetry: () => ref.invalidate(statsDataProvider));
      }
      return const Center(child: CircularProgressIndicator());
    }

    // Month never uses the generic empty state: the calendar stays visible
    // with an all-base grid and its own one-line message (A13, FR-DSH-12).
    if (viewModel.isEmpty &&
        viewModel.selection.kind != StatsRangeKind.month) {
      if (filter.isFiltered) {
        return FilteredEmptyState(
          onClear: () => ref.read(statsFilterProvider.notifier).clearAll(),
        );
      }
      return StatsEmptyState(
        mode: viewModel.selection.kind,
        onAddSession: () => context.push(AppRoutes.sessionNew),
      );
    }

    final Widget view = switch (viewModel.summary) {
      final DaySummary summary => StatsDayView(
        summary: summary,
        plans: viewModel.breakdown,
        sessions: dayDetail?.sessions ?? const <DaySessionEntry>[],
        zone: zone,
        onSessionTap: (DaySessionEntry item) =>
            context.push(AppRoutes.sessionDetailPath(item.id)),
      ),
      final WeekSummary summary => StatsWeekView(
        summary: summary,
        plans: viewModel.breakdown,
        chartData: weekChart,
        onDayTap: (DateTime date) =>
            context.push(_dayDetailPath(date)),
      ),
      final MonthSummary summary => StatsMonthView(
        summary: summary,
        plans: viewModel.breakdown,
        heatmap: monthHeatmap,
        onDayTap: (DateTime date) => context.push(_dayDetailPath(date)),
      ),
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        kScreenPaddingH,
        kSpace16,
        kScreenPaddingH,
        kStatsListBottomPadding,
      ),
      child: view,
    );
  }
}

class _StatsError extends StatelessWidget {
  const _StatsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.error_outline, size: kSpace32, color: scheme.error),
            const SizedBox(height: kSpace16),
            Text(
              kStatsErrorText,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: kSpace24),
            FilledButton(
              onPressed: onRetry,
              child: const Text(kStatsRetryLabel),
            ),
          ],
        ),
      ),
    );
  }
}
