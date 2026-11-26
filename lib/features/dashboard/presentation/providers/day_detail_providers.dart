import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/core/filters/presentation/resolved_filter_provider.dart';
import 'package:studymates/core/filters/presentation/session_filter_notifier.dart';

import '../../../settings/presentation/settings_providers.dart';
import '../../../timer/presentation/providers/today_providers.dart';
import '../../domain/day_detail.dart';
import '../../domain/stats_range.dart';
import '../../domain/stats_repository.dart';
import 'stats_providers.dart';
import 'stats_selection_provider.dart';

/// The study date behind one Day Detail route key (decision D6).
///
/// A valid `yyyy-MM-dd` key is used as-is; an invalid one falls back to the
/// current study day instead of throwing. Only an invalid key watches
/// [todayStudyDayProvider], so a valid route does not depend on settings.
final dayDetailDateProvider = Provider.autoDispose.family<DateOnly, String>((
  ref,
  String key,
) {
  final DateOnly? parsed = tryParseStudyDateKey(key);
  if (parsed != null) return parsed;
  return ref.watch(todayStudyDayProvider);
});

/// Reactive Day Detail data for the route key `yyyy-MM-dd` (D17).
///
/// Queries exactly the study-day window, so day attribution, the day total and
/// `continuesPastDayEnd` are identical to the Stats Day view (D16). Re-emits
/// after any session/plan/subject change, a day-start change or a zone change.
final dayDetailProvider = StreamProvider.autoDispose.family<DayDetail, String>((
  ref,
  String key,
) {
  final DateOnly studyDate = ref.watch(dayDetailDateProvider(key));
  final int dayStartMinutes = ref.watch(dayStartMinutesProvider);
  final ZoneRules zone = ref.watch(zoneRulesProvider);
  final StatsRepository repository = ref.watch(statsRepositoryProvider);
  final SessionCriteria criteria = ref.watch(
    resolvedFilterProvider(
      FilterTarget.stats,
    ).select((ResolvedFilter resolved) => resolved.criteria),
  );
  final StatsRangeWindow window = StatsRangeResolver.resolve(
    kind: StatsRangeKind.day,
    selectedDate: studyDate,
    dayStartMinutes: dayStartMinutes,
    zone: zone,
  );
  return repository
      .watchCompletedSessions(window, criteria: criteria)
      .map(
        (sessions) => DayDetailBuilder.build(
          studyDate: studyDate,
          sessions: sessions,
          dayStartMinutes: dayStartMinutes,
          zone: zone,
        ),
      );
});
