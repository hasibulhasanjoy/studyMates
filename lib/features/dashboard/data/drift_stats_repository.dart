import 'package:drift/drift.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/filters/data/session_criteria_predicate.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/domain/stats_repository.dart';
import 'package:studymates/features/dashboard/domain/stats_session.dart';
import 'package:studymates/features/timer/data/session_mappers.dart';
import 'package:studymates/features/timer/domain/segment.dart';

/// The single sessions query behind the dashboard and lifetime totals.
///
/// COMPLETED sessions joined to their plan (inner), optional subject (left)
/// and segments (left), ordered so that grouping needs no second sort. The
/// bounds, subject filter, T-33 [criteria] and status predicate narrow the
/// read; the
/// segment join uses `idx_session_segments_session_start` (asserted by the
/// query-plan test).
///
/// Exposed top level so tests can introspect the exact SQL the repository
/// runs.
JoinedSelectStatement<HasResultSet, dynamic> buildCompletedSessionsQuery(
  AppDatabase db, {
  int? startMs,
  int? endMs,
  String? subjectId,
  bool newestFirst = false,
  SessionCriteria criteria = SessionCriteria.none,
}) {
  Expression<bool> predicate = db.sessions.status.equals(
    dbconv.SessionStatus.completed.storedValue,
  );
  if (startMs != null) {
    predicate = predicate &
        db.sessions.startedAt.isBiggerOrEqualValue(startMs);
  }
  if (endMs != null) {
    predicate = predicate & db.sessions.startedAt.isSmallerThanValue(endMs);
  }
  if (subjectId != null) {
    predicate = predicate & db.sessions.subjectId.equals(subjectId);
  }
  if (!criteria.isEmpty) {
    predicate = predicate & buildSessionCriteriaPredicate(db, criteria);
  }

  final OrderingTerm startedAt = newestFirst
      ? OrderingTerm.desc(db.sessions.startedAt)
      : OrderingTerm.asc(db.sessions.startedAt);
  final OrderingTerm id = newestFirst
      ? OrderingTerm.desc(db.sessions.id)
      : OrderingTerm.asc(db.sessions.id);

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
      ..where(predicate)
      ..orderBy([
        startedAt,
        id,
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
  Stream<List<StatsSession>> watchCompletedSessions(
    StatsRangeWindow window, {
    SessionCriteria criteria = SessionCriteria.none,
  }) {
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
      criteria: criteria,
    ).watch().map(_group);
  }

  @override
  Stream<List<StatsSession>> watchAllCompleted() {
    return buildCompletedSessionsQuery(_db).watch().map(_group);
  }

  @override
  Stream<List<StatsSession>> watchRecentCompletedForSubject(
    String subjectId, {
    int limit = 10,
  }) {
    if (limit <= 0) {
      return Stream<List<StatsSession>>.value(const <StatsSession>[]);
    }
    // Keep the LIMIT at session level: limiting the joined rows would cut a
    // session's segments in half. The main query repeats the subject filter
    // so the plan/subject joins stay indexed, and orders newest first.
    final ids = _db.selectOnly(_db.sessions)
          ..addColumns(<Expression<Object>>[_db.sessions.id])
          ..where(
            _db.sessions.subjectId.equals(subjectId) &
                _db.sessions.status.equals(
                  dbconv.SessionStatus.completed.storedValue,
                ),
          )
          ..orderBy(<OrderingTerm>[
            OrderingTerm.desc(_db.sessions.startedAt),
            OrderingTerm.desc(_db.sessions.id),
          ])
          ..limit(limit);
    final query = buildCompletedSessionsQuery(
      _db,
      subjectId: subjectId,
      newestFirst: true,
    )..where(_db.sessions.id.isInQuery(ids));
    return query.watch().map(_group);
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