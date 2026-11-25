import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/db/app_database.dart';
import '../../../../core/domain/time/date_only.dart';
import '../../../../core/domain/time/zone_rules.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../../timer/presentation/providers/today_providers.dart';
import '../../data/drift_stats_repository.dart';
import '../../domain/stats_calculator.dart';
import '../../domain/stats_range.dart';
import '../../domain/stats_repository.dart';
import '../../domain/stats_result.dart';

/// What the Stats screen is asking for: a range kind plus the selected study
/// day (functional spec FR-DSH-1).
///
/// Immutable with value equality so it can be a `family` key; an equal request
/// reuses the same provider state.
final class StatsRequest {
  /// Creates a request.
  const StatsRequest({required this.kind, required this.selectedDate});

  /// Day, Week or Month.
  final StatsRangeKind kind;

  /// The day the user is looking at; for Week it is the last day.
  final DateOnly selectedDate;

  @override
  bool operator ==(Object other) =>
      other is StatsRequest &&
      kind == other.kind &&
      selectedDate == other.selectedDate;

  @override
  int get hashCode => Object.hash(kind, selectedDate);

  @override
  String toString() => 'StatsRequest(${kind.name}, $selectedDate)';
}

/// Repository wiring for the dashboard numbers.
final statsRepositoryProvider = Provider<StatsRepository>((ref) {
  return DriftStatsRepository(ref.watch(appDatabaseProvider));
});

/// The resolved window for [request], recomputed when the day-start setting or
/// the zone changes (functional spec FR-DSH-9/10).
final statsWindowProvider =
    Provider.autoDispose.family<StatsRangeWindow, StatsRequest>((ref, request) {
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
final statsResultProvider =
    StreamProvider.autoDispose.family<StatsResult, StatsRequest>((
      ref,
      request,
    ) {
      final StatsRangeWindow window = ref.watch(statsWindowProvider(request));
      final int dayStartMinutes = ref.watch(dayStartMinutesProvider);
      final ZoneRules zone = ref.watch(zoneRulesProvider);
      final StatsRepository repository = ref.watch(statsRepositoryProvider);
      return repository.watchCompletedSessions(window).map(
        (sessions) => StatsCalculator.calculate(
          window: window,
          sessions: sessions,
          dayStartMinutes: dayStartMinutes,
          zone: zone,
        ),
      );
    });
