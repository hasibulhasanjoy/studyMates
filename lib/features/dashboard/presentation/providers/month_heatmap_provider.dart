import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/time/date_only.dart';
import '../../domain/month_heatmap_data.dart';
import '../../domain/stats_range.dart';
import '../../domain/stats_result.dart';
import 'stats_providers.dart';
import 'stats_selection_provider.dart';

/// The month calendar heatmap for the currently loaded Month result (T-30).
///
/// Derived view only: it reuses the per-day totals already queried
/// by [statsDataProvider] and never reads sessions again. While a Month range
/// reloads, the previous grid stays visible, consistent with the summary
/// cards that are still on screen (A14). In Day or Week mode the value is
/// loading, because the Month view is not shown then.
final monthHeatmapProvider = Provider.autoDispose<AsyncValue<MonthHeatmapData>>(
  (ref) {
    final DateOnly today = ref.watch(todayStudyDayProvider);
    final AsyncValue<StatsResult> data = ref.watch(statsDataProvider);

    return data.when(
      skipLoadingOnReload: true,
      data: (StatsResult result) {
        if (result.window.kind != StatsRangeKind.month) {
          return const AsyncLoading<MonthHeatmapData>();
        }
        return AsyncData<MonthHeatmapData>(_build(result, today));
      },
      loading: () => const AsyncLoading<MonthHeatmapData>(),
      error: (Object error, StackTrace stackTrace) =>
          AsyncError<MonthHeatmapData>(error, stackTrace),
    );
  },
);

MonthHeatmapData _build(StatsResult result, DateOnly today) {
  final DateOnly first = result.window.firstDay;
  return buildMonthHeatmap(
    month: DateTime(first.year, first.month, 1),
    dayTotalsMs: <DateTime, int>{
      for (final DayStats day in result.days)
        DateTime(day.date.year, day.date.month, day.date.day): day.totalMs,
    },
    today: DateTime(today.year, today.month, today.day),
  );
}
