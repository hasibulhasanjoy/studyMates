library;

import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/session_duration.dart';

/// A single completed session row for the Today screen.
///
/// [title] is the subject name, or the plan name when there is no subject.
/// [colorArgb] is the dot colour from [subjectDisplayColor].
/// [startedAtMs]/[endedAtMs] are UTC epoch milliseconds from the session (I4).
/// [durationMs] is the studied duration with pauses excluded.
final class TodaySessionRow {
  const TodaySessionRow({
    required this.sessionId,
    required this.planId,
    required this.subjectId,
    required this.title,
    required this.colorArgb,
    required this.startedAtMs,
    required this.endedAtMs,
    required this.durationMs,
  });

  final String sessionId;
  final String planId;
  final String? subjectId;
  final String title;
  final int colorArgb;
  final int startedAtMs;
  final int endedAtMs;
  final int durationMs;
}

/// One slice of the stacked study bar.
final class StackSegment {
  const StackSegment({
    required this.colorArgb,
    required this.durationMs,
    required this.fraction,
  });

  /// ARGB colour for this slice.
  final int colorArgb;

  /// Studied duration for this (plan, subject) pair, in milliseconds.
  final int durationMs;

  /// Share of [TodaySummary.totalMs], in 0.0..1.0.
  final double fraction;
}

/// Aggregated Today screen data: total time, session rows and stack segments.
///
/// NOTE(T-32): this pure aggregation lives here so it can later migrate to
/// [StatsCalculator] without changing callers.
final class TodaySummary {
  const TodaySummary({
    required this.totalMs,
    required this.rows,
    required this.stack,
  });

  /// Total studied duration across [rows], in milliseconds.
  final int totalMs;

  /// Completed sessions in the window, sorted ascending by [startedAtMs].
  final List<TodaySessionRow> rows;

  /// Stack bar slices, ordered by duration descending.
  final List<StackSegment> stack;
}

/// Builds a [TodaySummary] from completed sessions and live plan/subject lookups.
///
/// Defensive per spec D9: a session whose plan or subject lookup is missing is
/// still counted, titled `Study session` and coloured with the default plan
/// colour. Sessions that are not COMPLETED are skipped (FR-EDT-7).
TodaySummary buildTodaySummary({
  required List<Session> sessions,
  required Map<String, Plan> plans,
  required Map<String, Subject> subjects,
  required int nowMs,
}) {
  final completed = <Session>[];
  for (final session in sessions) {
    if (session.status == SessionStatus.completed) {
      completed.add(session);
    }
  }

  // Ascending by started_at, tie-break by id for determinism.
  completed.sort((a, b) {
    final c = a.startedAt.compareTo(b.startedAt);
    if (c != 0) return c;
    return a.id.compareTo(b.id);
  });

  final rows = <TodaySessionRow>[];
  final durationByKey = <String, int>{};

  for (final session in completed) {
    final plan = plans[session.planId];
    final subject = session.subjectId == null
        ? null
        : subjects[session.subjectId];

    final colorArgb = subjectDisplayColor(plan?.color, subject?.color);
    final title = subject?.name ?? plan?.name ?? 'Study session';
    final durationMs = sessionDuration(session.segments, nowMs).inMilliseconds;

    rows.add(
      TodaySessionRow(
        sessionId: session.id,
        planId: session.planId,
        subjectId: session.subjectId,
        title: title,
        colorArgb: colorArgb,
        startedAtMs: session.startedAt,
        endedAtMs: session.endedAt ?? session.startedAt,
        durationMs: durationMs,
      ),
    );

    final key = '${session.planId}\u0000${session.subjectId ?? ''}';
    durationByKey[key] = (durationByKey[key] ?? 0) + durationMs;
  }

  final totalMs = rows.fold<int>(0, (sum, row) => sum + row.durationMs);

  // Stack: duration descending, tie-break by key for determinism.
  final entries = durationByKey.entries.toList()
    ..sort((a, b) {
      final c = b.value.compareTo(a.value);
      if (c != 0) return c;
      return a.key.compareTo(b.key);
    });

  final stack = <StackSegment>[];
  for (final entry in entries) {
    final parts = entry.key.split('\u0000');
    final planId = parts[0];
    final subjectId = parts[1].isEmpty ? null : parts[1];
    final plan = plans[planId];
    final subject = subjectId == null ? null : subjects[subjectId];

    stack.add(
      StackSegment(
        colorArgb: subjectDisplayColor(plan?.color, subject?.color),
        durationMs: entry.value,
        fraction: totalMs == 0 ? 0.0 : entry.value / totalMs,
      ),
    );
  }

  return TodaySummary(totalMs: totalMs, rows: rows, stack: stack);
}
