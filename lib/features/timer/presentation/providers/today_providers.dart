import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/time/date_only.dart';
import '../../../../core/domain/time/study_day.dart';
import '../../../../core/domain/time/zone_rules.dart';
import '../../../plans/domain/plan.dart';
import '../../../plans/domain/subject.dart';
import '../../../plans/presentation/providers/library_providers.dart';
import '../../../settings/presentation/settings_providers.dart';
import '../../data/timer_providers.dart';
import '../../domain/greeting.dart';
import '../../domain/session.dart';
import '../../domain/today_summary.dart';

/// The clock zone used to turn instants into local wall-clock time.
///
/// Defaults to the device zone; tests override with a fixed zone so the study
/// day rollover is deterministic (decision D2/D3).
final zoneRulesProvider = Provider<ZoneRules>((_) => DeviceZone());

/// Time-of-day greeting for the current moment (decision D1).
final greetingProvider = Provider<String>((ref) {
  final nowMs = ref.watch(clockProvider)();
  final local = ref.watch(zoneRulesProvider).toWallClock(nowMs);
  return greetingFor(local);
});

/// The current study-day window: its calendar date and half-open UTC range.
///
/// Recomputes when the clock or the `dayStartMinutes` setting changes, and
/// schedules a single `Timer` to invalidate itself at `endMs` so the window
/// rolls over to the next study day without polling (decision D3). The timer
/// is cancelled on dispose.
final class StudyDayWindow {
  const StudyDayWindow({
    required this.date,
    required this.startMs,
    required this.endMs,
  });

  final DateOnly date;
  final int startMs;
  final int endMs;
}

final currentStudyDayWindowProvider = Provider.autoDispose<StudyDayWindow>((
  ref,
) {
  final nowMs = ref.watch(clockProvider)();
  final dayStart = ref.watch(dayStartMinutesProvider);
  final zone = ref.watch(zoneRulesProvider);
  final date = StudyDay.studyDayOf(nowMs, dayStart, zone);
  final (start: startMs, end: endMs) = StudyDay.studyDayRange(
    date,
    dayStart,
    zone,
  );

  final delay = endMs - nowMs;
  if (delay > 0) {
    final timer = Timer(
      Duration(milliseconds: delay),
      () => ref.invalidateSelf(),
    );
    ref.onDispose(timer.cancel);
  }

  return StudyDayWindow(date: date, startMs: startMs, endMs: endMs);
});

/// All plans, including archived ones, for the today summary lookups (D7).
final allPlansProvider = StreamProvider.autoDispose<List<Plan>>((ref) {
  return ref.watch(planRepositoryProvider).watchPlans(includeArchived: true);
});

/// All subjects, including archived ones, for the today summary lookups (D7).
final allSubjectsProvider = StreamProvider.autoDispose<List<Subject>>((ref) {
  return ref
      .watch(subjectRepositoryProvider)
      .watchAllSubjects(includeArchived: true);
});

/// Completed sessions started in the half-open range `[startMs, endMs)`.
final completedSessionsProvider =
    StreamProvider.family<List<Session>, ({int startMs, int endMs})>((
      ref,
      range,
    ) {
      return ref
          .watch(timerRepositoryProvider)
          .watchCompletedSessionsStartedBetween(range.startMs, range.endMs);
    });

/// Aggregated today summary, derived from the window, plans, subjects and the
/// completed-sessions stream (decision D8).
final todaySummaryProvider = Provider.autoDispose<AsyncValue<TodaySummary>>((
  ref,
) {
  final window = ref.watch(currentStudyDayWindowProvider);
  final nowMs = ref.watch(clockProvider)();
  final plansAsync = ref.watch(allPlansProvider);
  final subjectsAsync = ref.watch(allSubjectsProvider);
  final sessionsAsync = ref.watch(
    completedSessionsProvider((startMs: window.startMs, endMs: window.endMs)),
  );

  if (plansAsync.isLoading ||
      subjectsAsync.isLoading ||
      sessionsAsync.isLoading) {
    return const AsyncLoading<TodaySummary>();
  }
  final error = plansAsync.error ?? subjectsAsync.error ?? sessionsAsync.error;
  if (error != null) {
    return AsyncError<TodaySummary>(error, StackTrace.empty);
  }

  return AsyncValue.data(
    buildTodaySummary(
      sessions: sessionsAsync.requireValue,
      plans: {for (final plan in plansAsync.requireValue) plan.id: plan},
      subjects: {
        for (final subject in subjectsAsync.requireValue) subject.id: subject,
      },
      nowMs: nowMs,
    ),
  );
});
