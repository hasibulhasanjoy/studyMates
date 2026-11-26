import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/domain/time/date_only.dart';
import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/filters/domain/session_filter.dart';
import '../../../../core/filters/presentation/resolved_filter_provider.dart';
import '../../../../core/filters/presentation/session_filter_notifier.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../../timer/presentation/providers/today_providers.dart';
import '../../data/drift_stats_repository.dart';
import '../../domain/stats_breakdown.dart';
import '../../domain/stats_calculator.dart';
import '../../domain/stats_date_label.dart';
import '../../domain/stats_range.dart';
import '../../domain/stats_range_selection.dart';
import '../../domain/stats_repository.dart';
import '../../domain/stats_result.dart';
import '../../domain/stats_summary.dart';
import '../../domain/week_chart_data.dart';
import 'stats_selection_provider.dart';

/// T-27's family key for a Stats range request.
///
/// The canonical type is now [StatsSelection] (T-28), which adds range bounds
/// and navigation; the typedef keeps the T-27 provider family and its tests
/// unchanged.
typedef StatsRequest = StatsSelection;

/// Repository wiring for the dashboard numbers.
final statsRepositoryProvider = Provider<StatsRepository>((ref) {
  return DriftStatsRepository(ref.watch(appDatabaseProvider));
});

/// The resolved window for [request], recomputed when the day-start setting or
/// the zone changes (functional spec FR-DSH-9/10).
final statsWindowProvider = Provider.autoDispose
    .family<StatsRangeWindow, StatsRequest>((ref, request) {
      return StatsRangeResolver.resolve(
        kind: request.kind,
        selectedDate: request.selectedDate,
        dayStartMinutes: ref.watch(dayStartMinutesProvider),
        zone: ref.watch(zoneRulesProvider),
      );
    });

/// Reactive dashboard data: the watched sessions of the request's window,
/// mapped through the pure calculator.
///
/// Re-emits after a session start/stop/edit/delete, a plan or subject rename,
/// a day-start change or a zone change; the UI never needs a manual refresh.
final statsResultProvider = StreamProvider.autoDispose
    .family<StatsResult, StatsRequest>(
      (ref, request) => _watchStats(ref, request),
    );

/// One reactive Stats stream for exactly [request]'s window.
///
/// Shared by the T-27 family and the T-28 screen provider so both use the same
/// bounded query and calculator.
Stream<StatsResult> _watchStats(Ref ref, StatsRequest request) {
  final StatsRangeWindow window = ref.watch(statsWindowProvider(request));
  final int dayStartMinutes = ref.watch(dayStartMinutesProvider);
  final ZoneRules zone = ref.watch(zoneRulesProvider);
  final StatsRepository repository = ref.watch(statsRepositoryProvider);
  final SessionCriteria criteria = ref.watch(
    resolvedFilterProvider(
      FilterTarget.stats,
    ).select((ResolvedFilter resolved) => resolved.criteria),
  );
  return repository
      .watchCompletedSessions(window, criteria: criteria)
      .map(
        (sessions) => StatsCalculator.calculate(
          window: window,
          sessions: sessions,
          dayStartMinutes: dayStartMinutes,
          zone: zone,
        ),
      );
}

/// The reactive Stats data for the visible selection.
///
/// This is a single provider rather than a family on the request so that a
/// range change reloads the same element: Riverpod then keeps the previous
/// [StatsResult] while the new window loads (A14). It always queries exactly
/// the visible window through [statsWindowProvider] and never the whole table.
final statsDataProvider = StreamProvider.autoDispose<StatsResult>((ref) {
  final StatsSelection selection = ref.watch(effectiveStatsSelectionProvider);
  return _watchStats(ref, selection);
});

/// The T-29 week chart projection for the currently loaded Week result.
///
/// Null while no Week result exists (first load, error, or another mode). The
/// chart is derived from the result's own window, so during a range reload it
/// stays consistent with the summary cards that are still on screen (A14).
final weekChartDataProvider = Provider.autoDispose<WeekChartData?>((ref) {
  final AsyncValue<StatsResult> async = ref.watch(statsDataProvider);
  final StatsResult? result = async.value;
  if (result == null || result.window.kind != StatsRangeKind.week) {
    return null;
  }

  final DateOnly selected = result.window.selectedDate;
  return WeekChartData.fromStats(
    selectedDate: DateTime(selected.year, selected.month, selected.day),
    result: result,
  );
});

/// Everything the Stats screen renders for one range: selection, label, arrow
/// state, summary and the ranked breakdown.
final class StatsViewModel {
  /// Creates a view model.
  const StatsViewModel({
    required this.selection,
    required this.label,
    required this.canGoNext,
    required this.summary,
    required this.breakdown,
    required this.isEmpty,
    this.isRefreshing = false,
  });

  /// The range mode and selected date currently shown.
  final StatsSelection selection;

  /// The date label under the arrows (A15).
  final String label;

  /// False when the range already reaches today (A4).
  final bool canGoNext;

  /// Summary card data for the mode (A16).
  final StatsSummary summary;

  /// Ranked plan-then-subject rows (A8-A10).
  final List<PlanBreakdown> breakdown;

  /// True when the range holds no session at all (A13).
  final bool isEmpty;

  /// True while a new range loads over previously shown numbers (A14).
  final bool isRefreshing;
}

/// Maps [statsDataProvider] into the screen view model.
///
/// While a range of the same mode reloads, the previous numbers stay visible
/// with [StatsViewModel.isRefreshing] set, so the screen never flashes a
/// spinner over data it already showed (A14). A mode switch shows loading
/// because the previous result has the wrong shape for the new cards.
final statsViewModelProvider = Provider.autoDispose<AsyncValue<StatsViewModel>>(
  (ref) {
    final StatsSelection selection = ref.watch(effectiveStatsSelectionProvider);
    final DateOnly today = ref.watch(todayStudyDayProvider);
    final AsyncValue<StatsResult> data = ref.watch(statsDataProvider);

    return data.when(
      skipLoadingOnReload: data.value?.window.kind == selection.kind,
      data: (StatsResult result) => AsyncData<StatsViewModel>(
        StatsViewModel(
          selection: selection,
          label: statsDateLabel(selection, today),
          canGoNext: selection.canGoNext(today),
          summary: StatsSummary.from(selection.kind, result),
          breakdown: buildStatsBreakdown(result),
          isEmpty: result.isEmpty,
          isRefreshing: data.isLoading,
        ),
      ),
      loading: () => const AsyncLoading<StatsViewModel>(),
      error: (Object error, StackTrace stackTrace) =>
          AsyncError<StatsViewModel>(error, stackTrace),
    );
  },
);
