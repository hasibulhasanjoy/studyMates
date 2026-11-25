import 'package:drift/drift.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_repository.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/timer/data/session_mappers.dart';
import 'package:studymates/features/timer/domain/segment.dart';

/// The single bounded query behind the dashboard.
///
/// COMPLETED sessions with `started_at` in `[startMs, endMs)`, joined to
/// their plan (inner), optional subject (left) and segments (left), ordered so
/// that grouping needs no second sort. The status/started_at predicates use
/// the `idx_sessions_status` / `idx_sessions_started_at` indexes; the segment
/// join uses `idx_session_segments_session_start` (asserted by the
/// query-plan test).
///
/// Exposed top level so the query-plan test can introspect the exact SQL the
/// repository runs.
JoinedSelectStatement<HasResultSet, dynamic> buildCompletedSessionsQuery(
  AppDatabase db, {
  required int startMs,
  required int endMs,
}) {
  return db.select(db.sessions).join([
        innerJoin(db.plans, db.plans.id.equalsExp(db.sessions.planId)),
        leftOuterJoin(
          db.subjects,
          db.subjects.id.equalsExp(db.sessions.subjectId),
        ),
        leftOuterJoin(
          db.sessionSegments,
          db.sessionSegments.sessionId.equalsExp(db.sessions.id),
        ),
      ])
      ..where(
        db.sessions.status.equals(dbconv.SessionStatus.completed.storedValue) &
            db.sessions.startedAt.isBiggerOrEqualValue(startMs) &
            db.sessions.startedAt.isSmallerThanValue(endMs),
      )
      ..orderBy([
        OrderingTerm.asc(db.sessions.startedAt),
        OrderingTerm.asc(db.sessions.id),
        OrderingTerm.asc(db.sessionSegments.startAt),
        OrderingTerm.asc(db.sessionSegments.id),
      ]);
}

/// Drift-backed [StatsRepository].
///
/// One join query per emission; Drift watches the four joined tables, so a
/// change to a session, its segments, its plan name/colour or its subject
/// name/colour re-runs the query and notifies the dashboard.
final class DriftStatsRepository implements StatsRepository {
  /// Creates the repository over [db].
  DriftStatsRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<StatsSession>> watchCompletedSessions(StatsRangeWindow window) {
    if (window.endMs <= window.startMs) {
      throw ArgumentError.value(
        window.endMs,
        'window.endMs',
        'must be greater than window.startMs (${window.startMs})',
      );
    }
    return buildCompletedSessionsQuery(
      _db,
      startMs: window.startMs,
      endMs: window.endMs,
    ).watch().map(_group);
  }

  List<StatsSession> _group(List<TypedResult> rows) {
    final Map<String, _SessionBuilder> byId = <String, _SessionBuilder>{};
    for (final TypedResult row in rows) {
      final SessionRow session = row.readTable(_db.sessions);
      final _SessionBuilder builder = byId.putIfAbsent(
        session.id,
        () => _SessionBuilder(
          session: session,
          plan: row.readTable(_db.plans),
          subject: row.readTableOrNull(_db.subjects),
        ),
      );
      final SegmentRow? segment = row.readTableOrNull(_db.sessionSegments);
      if (segment != null) {
        builder.segments.add(segmentFromRow(segment));
      }
    }
    return <StatsSession>[
      for (final _SessionBuilder builder in byId.values) builder.build(),
    ];
  }
}

final class _SessionBuilder {
  _SessionBuilder({
    required this.session,
    required this.plan,
    required this.subject,
  });

  final SessionRow session;
  final PlanRow plan;
  final SubjectRow? subject;
  final List<Segment> segments = <Segment>[];

  StatsSession build() {
    return StatsSession(
      id: session.id,
      planId: session.planId,
      planName: plan.name,
      planColor: plan.color,
      subjectId: session.subjectId,
      subjectName: subject?.name,
      subjectColor: subject?.color,
      startedAtMs: session.startedAt,
      endedAtMs: session.endedAt ?? session.startedAt,
      note: session.note,
      source: sessionSourceFromRow(session.source),
      needsReview: session.needsReview,
      segments: segments,
    );
  }
}
