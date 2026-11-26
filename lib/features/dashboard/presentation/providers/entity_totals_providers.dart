import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../domain/entity_totals.dart';
import '../../domain/plan_sparkline.dart';
import '../../domain/stats_session.dart';
import 'stats_providers.dart';

/// Every COMPLETED session with its plan, subject and segments (T-32).
///
/// One shared lifetime stream behind the Library, both detail screens and
/// the Subject Picker, so their totals can never disagree. Active sessions
/// are filtered out by [StatsRepository.watchAllCompleted] (FR-EDT-7).
final allCompletedSessionsProvider =
    StreamProvider.autoDispose<List<StatsSession>>((ref) {
      return ref.watch(statsRepositoryProvider).watchAllCompleted();
    });

/// Lifetime totals per plan and subject, from [StatsCalculator] (T-32).
///
/// Derived purely from [allCompletedSessionsProvider], so a new, edited,
/// deleted or moved session updates every total reactively. The study-day
/// setting does not change a lifetime sum; it is watched only because the
/// calculator needs a bucketing zone and day start.
final entityTotalsProvider = Provider.autoDispose<AsyncValue<EntityTotals>>((
  ref,
) {
  final AsyncValue<List<StatsSession>> sessions = ref.watch(
    allCompletedSessionsProvider,
  );
  final int dayStartMinutes = ref.watch(dayStartMinutesProvider);
  final ZoneRules zone = ref.watch(zoneRulesProvider);
  return sessions.whenData(
    (List<StatsSession> list) => EntityTotals.fromSessions(
      sessions: list,
      dayStartMinutes: dayStartMinutes,
      zone: zone,
    ),
  );
});

/// Lifetime studied milliseconds of plan [planId] (T-32).
///
/// Loading and error both read as `null` (the UI shows `–`), never a fake
/// `0m`; a genuinely unstudied plan resolves to `0`.
final planTotalMsProvider = Provider.autoDispose
    .family<AsyncValue<int>, String>((ref, planId) {
      return ref
          .watch(entityTotalsProvider)
          .whenData((EntityTotals totals) => totals.planTotal(planId));
    });

/// Lifetime studied milliseconds of subject [subjectId] (T-32).
final subjectTotalMsProvider = Provider.autoDispose
    .family<AsyncValue<int>, String>((ref, subjectId) {
      return ref
          .watch(entityTotalsProvider)
          .whenData((EntityTotals totals) => totals.subjectTotal(subjectId));
    });

/// Lifetime milliseconds plan [planId] spent without a subject (T-32).
///
/// Plan Detail only renders the `No subject` row when this is above zero.
final planNoSubjectTotalMsProvider = Provider.autoDispose
    .family<AsyncValue<int>, String>((ref, planId) {
      return ref
          .watch(entityTotalsProvider)
          .whenData((EntityTotals totals) => totals.noSubjectTotal(planId));
    });

/// The last seven study days of plan [planId] for its sparkline (T-32).
///
/// `now` is read from the injected clock once per rebuild; the widget does
/// not animate or tick, so midnight does not redraw it by itself.
final planSparklineProvider = Provider.autoDispose
    .family<AsyncValue<List<SparklinePoint>>, String>((ref, planId) {
      final AsyncValue<List<StatsSession>> sessions = ref.watch(
        allCompletedSessionsProvider,
      );
      final int nowMs = ref.watch(clockProvider)();
      final int dayStartMinutes = ref.watch(dayStartMinutesProvider);
      final ZoneRules zone = ref.watch(zoneRulesProvider);
      return sessions.whenData(
        (List<StatsSession> list) => buildPlanSparkline(
          sessions: list,
          planId: planId,
          nowMs: nowMs,
          dayStartMinutes: dayStartMinutes,
          zone: zone,
        ),
      );
    });

/// The newest COMPLETED sessions of [subjectId], newest first (T-32).
///
/// Backed by a limited query so Subject Detail never reads the subject's
/// whole history; it re-emits after any edit, delete or new session.
final subjectRecentSessionsProvider = StreamProvider.autoDispose
    .family<List<StatsSession>, String>((ref, subjectId) {
      return ref
          .watch(statsRepositoryProvider)
          .watchRecentCompletedForSubject(subjectId);
    });
