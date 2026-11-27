import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/time/date_only.dart';
import '../../../core/domain/time/zone_rules.dart';

import '../../../core/filters/presentation/resolved_filter_provider.dart';
import '../../../core/filters/presentation/session_filter_bar.dart';
import '../../../core/filters/presentation/session_filter_notifier.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_loading.dart';
import '../../../core/widgets/empty_state_copy.dart';
import '../../../core/widgets/settings_action.dart';
import '../../recovery/presentation/widgets/pending_session_banner.dart';
import '../../settings/presentation/settings_providers.dart';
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
        ? ref.watch(dayDetailProvider(selection.selectedDate.toString())).value
        : null;
    final ResolvedFilter filter = ref.watch(
      resolvedFilterProvider(FilterTarget.stats),
    );
    final int dayStartMinutes = ref.watch(dayStartMinutesProvider);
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
              selection,
              dayStartMinutes,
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
    StatsSelection selection,
    int dayStartMinutes,
  ) {
    final StatsViewModel? viewModel = async.value;
    if (viewModel == null) {
      if (async.hasError) {
        return AppErrorState(
          key: const Key('stats_error'),
          error: async.error,
          stackTrace: async.stackTrace,
          onRetry: () => ref.invalidate(statsDataProvider),
        );
      }
      return const AppLoading(key: Key('stats_loading'));
    }

    if (viewModel.isEmpty) {
      if (filter.isFiltered) {
        return AppEmptyState(
          key: const Key('stats_filtered_empty'),
          icon: Icons.filter_alt_off_outlined,
          message: EmptyStateCopy.statsFiltered,
          actionLabel: EmptyStateCopy.clearFilter,
          onAction: () => ref.read(statsFilterProvider.notifier).clearAll(),
        );
      }

      final DateOnly today = ref.watch(todayStudyDayProvider);
      final bool containsToday = viewModel.selection.containsDate(today);
      return StatsEmptyState(
        mode: viewModel.selection.kind,
        containsToday: containsToday,
        onAction: containsToday
            ? () => context.go(AppRoutes.today)
            : () => ref.read(statsSelectionProvider.notifier).goToToday(),
      );
    }

    final Widget view = switch (viewModel.summary) {
      final DaySummary summary => StatsDayView(
        summary: summary,
        plans: viewModel.breakdown,
        sessions: dayDetail?.sessions ?? const <DaySessionEntry>[],
        zone: zone,
        studyDate: selection.selectedDate,
        dayStartMinutes: dayStartMinutes,
        onSessionTap: (DaySessionEntry item) =>
            context.push(AppRoutes.sessionDetailPath(item.id)),
      ),
      final WeekSummary summary => StatsWeekView(
        summary: summary,
        plans: viewModel.breakdown,
        chartData: weekChart,
        onDayTap: (DateTime date) => context.push(_dayDetailPath(date)),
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
