import 'dart:async';

import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/converters.dart' as dbconv;
import '../../../core/db/tables.dart';
import '../../../core/filters/data/session_criteria_predicate.dart';
import '../../../core/filters/domain/session_filter.dart';
import '../../timer/domain/segment.dart' as domain;
import '../../timer/domain/session.dart' as domain;
import '../domain/log_repository.dart';
import '../domain/log_session_item.dart';

/// Drift-backed [LogRepository].
///
/// [watchLogPage] cannot use a Drift query stream directly: the rows come
/// from two queries (sessions with plan/subject, then their segments) and
/// Drift de-duplicates equal query results, which would swallow a re-emit.
/// Instead it subscribes to [GeneratedDatabase.tableUpdates] for the four
/// tables it reads before the first load, so no change can be missed, and
/// re-runs both queries on every update (decision D15).
final class DriftLogRepository implements LogRepository {
  /// Creates the repository over [db].
  DriftLogRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<LogPage> watchLogPage({
    required int limit,
    SessionCriteria criteria = SessionCriteria.none,
  }) {
    late final StreamController<LogPage> controller;
    StreamSubscription<Set<TableUpdate>>? updates;
    var loading = false;
    var dirty = false;

    Future<void> emit() async {
      if (loading) {
        // Serialize loads: the running load re-reads when it finishes, so
        // an older result can never overwrite a newer one.
        dirty = true;
        return;
      }
      loading = true;
      try {
        do {
          dirty = false;
          final LogPage page = await _load(limit, criteria);
          if (controller.isClosed || !controller.hasListener) return;
          controller.add(page);
        } while (dirty && !controller.isClosed);
      } catch (error, stackTrace) {
        if (!controller.isClosed) controller.addError(error, stackTrace);
      } finally {
        loading = false;
      }
    }

    controller = StreamController<LogPage>(
      onListen: () {
        updates = _db
            .tableUpdates(
              TableUpdateQuery.onAllTables(<TableInfo<Table, Object?>>[
                _db.sessions,
                _db.sessionSegments,
                _db.plans,
                _db.subjects,
              ]),
            )
            .listen((Set<TableUpdate> _) => unawaited(emit()));
        unawaited(emit());
      },
      onCancel: () async {
        final StreamSubscription<Set<TableUpdate>>? current = updates;
        updates = null;
        await current?.cancel();
      },
    );

    return controller.stream;
  }

  @override
  Future<LogSessionItem?> getSession(String sessionId) async {
    final TypedResult? row =
        await (_db.select(_db.sessions).join([
                  innerJoin(
                    _db.plans,
                    _db.plans.id.equalsExp(_db.sessions.planId),
                  ),
                  leftOuterJoin(
                    _db.subjects,
                    _db.subjects.id.equalsExp(_db.sessions.subjectId),
                  ),
                ])
                ..where(_db.sessions.id.equals(sessionId))
                ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;

    final Map<String, List<domain.Segment>> segmentsBySession =
        await _loadSegments(<String>[sessionId]);
    return _itemOf(
      session: _sessionOf(
        row.readTable(_db.sessions),
        segmentsBySession[sessionId] ?? const <domain.Segment>[],
      ),
      plan: row.readTable(_db.plans),
      subject: row.readTableOrNull(_db.subjects),
    );
  }

  /// Reads `limit + 1` matching sessions (newest first) and their segments.
  Future<LogPage> _load(int limit, SessionCriteria criteria) async {
    final List<TypedResult> rows =
        await (_db.select(_db.sessions).join([
                innerJoin(
                  _db.plans,
                  _db.plans.id.equalsExp(_db.sessions.planId),
                ),
                leftOuterJoin(
                  _db.subjects,
                  _db.subjects.id.equalsExp(_db.sessions.subjectId),
                ),
              ])
              ..where(buildSessionCriteriaPredicate(_db, criteria))
              ..orderBy([
                OrderingTerm.desc(_db.sessions.startedAt),
                OrderingTerm.desc(_db.sessions.id),
              ])
              ..limit(limit + 1))
            .get();

    final List<String> ids = <String>[
      for (final TypedResult row in rows) row.readTable(_db.sessions).id,
    ];
    final Map<String, List<domain.Segment>> segmentsBySession =
        await _loadSegments(ids);

    final List<LogSessionItem> items = <LogSessionItem>[
      for (final TypedResult row in rows)
        _itemOf(
          session: _sessionOf(
            row.readTable(_db.sessions),
            segmentsBySession[row.readTable(_db.sessions).id] ??
                const <domain.Segment>[],
          ),
          plan: row.readTable(_db.plans),
          subject: row.readTableOrNull(_db.subjects),
        ),
    ];

    return LogPage(items: items, hasMore: rows.length > limit);
  }

  /// One query for the segments of every session in [sessionIds] (no N+1).
  Future<Map<String, List<domain.Segment>>> _loadSegments(
    List<String> sessionIds,
  ) async {
    final Map<String, List<domain.Segment>> bySession =
        <String, List<domain.Segment>>{};
    if (sessionIds.isEmpty) return bySession;

    final List<SegmentRow> rows =
        await (_db.select(_db.sessionSegments)
              ..where((SessionSegments t) => t.sessionId.isIn(sessionIds))
              ..orderBy([
                (SessionSegments t) => OrderingTerm.asc(t.startAt),
                (SessionSegments t) => OrderingTerm.asc(t.id),
              ]))
            .get();
    for (final SegmentRow row in rows) {
      bySession
          .putIfAbsent(row.sessionId, () => <domain.Segment>[])
          .add(
            domain.Segment(id: row.id, startAt: row.startAt, endAt: row.endAt),
          );
    }
    return bySession;
  }

  LogSessionItem _itemOf({
    required domain.Session session,
    required PlanRow plan,
    required SubjectRow? subject,
  }) {
    return LogSessionItem(
      session: session,
      planName: plan.name,
      planColorArgb: plan.color,
      subjectName: subject?.name,
      subjectColorArgb: subject?.color,
    );
  }

  /// Maps a stored row without validating it: corrupt rows must still show
  /// (flagged incomplete) instead of killing the stream.
  domain.Session _sessionOf(SessionRow row, List<domain.Segment> segments) {
    return domain.Session(
      id: row.id,
      planId: row.planId,
      subjectId: row.subjectId,
      startedAt: row.startedAt,
      endedAt: row.endedAt,
      status: _statusOf(row.status),
      source: _sourceOf(row.source),
      note: row.note,
      needsReview: row.needsReview,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      segments: segments,
    );
  }

  domain.SessionStatus _statusOf(dbconv.SessionStatus status) {
    return switch (status) {
      dbconv.SessionStatus.running => domain.SessionStatus.running,
      dbconv.SessionStatus.paused => domain.SessionStatus.paused,
      dbconv.SessionStatus.completed => domain.SessionStatus.completed,
    };
  }

  domain.SessionSource _sourceOf(dbconv.SessionSource source) {
    return switch (source) {
      dbconv.SessionSource.timer => domain.SessionSource.timer,
      dbconv.SessionSource.manual => domain.SessionSource.manual,
    };
  }
}
