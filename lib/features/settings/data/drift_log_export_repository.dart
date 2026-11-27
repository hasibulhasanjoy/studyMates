import 'package:drift/drift.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/features/timer/data/session_mappers.dart';

import '../domain/log_export_item.dart';
import '../domain/log_export_repository.dart';

/// Drift-backed [LogExportRepository] (ticket T-35, decisions D1 and D13).
///
/// Two one-shot queries, never one per session: the completed sessions are
/// joined to their current plan and subject in a single read, and all their
/// segments are read in a second query ordered by `(session_id, start_at)`.
/// The segment read filters through a subquery rather than an `IN (...)` list,
/// so it has no SQLite variable limit however many sessions exist.
final class DriftLogExportRepository implements LogExportRepository {
  /// Creates the repository over [db].
  DriftLogExportRepository(this._db);

  final AppDatabase _db;

  @override
  Future<List<LogExportItem>> loadAllCompleted() async {
    final List<TypedResult> sessionRows =
        await (_db.select(_db.sessions).join(<Join<HasResultSet, dynamic>>[
              innerJoin(
                _db.plans,
                _db.plans.id.equalsExp(_db.sessions.planId),
              ),
              leftOuterJoin(
                _db.subjects,
                _db.subjects.id.equalsExp(_db.sessions.subjectId),
              ),
            ])
              ..where(
                _db.sessions.status.equals(
                  dbconv.SessionStatus.completed.storedValue,
                ),
              )
              ..orderBy(<OrderingTerm>[
                OrderingTerm.asc(_db.sessions.startedAt),
                OrderingTerm.asc(_db.sessions.id),
              ]))
            .get();

    final BaseSelectStatement<dynamic> completedIds =
        _db.selectOnly(_db.sessions)
          ..addColumns(<Expression<Object>>[_db.sessions.id])
          ..where(
            _db.sessions.status.equals(
              dbconv.SessionStatus.completed.storedValue,
            ),
          );

    final List<SegmentRow> segmentRows =
        await (_db.select(_db.sessionSegments)
              ..where(
                (SessionSegments segment) =>
                    segment.sessionId.isInQuery(completedIds),
              )
              ..orderBy(<OrderingTerm Function(SessionSegments)>[
                (SessionSegments segment) =>
                    OrderingTerm.asc(segment.sessionId),
                (SessionSegments segment) =>
                    OrderingTerm.asc(segment.startAt),
                (SessionSegments segment) => OrderingTerm.asc(segment.id),
              ]))
            .get();

    final Map<String, List<SegmentRow>> segmentsBySession =
        <String, List<SegmentRow>>{};
    for (final SegmentRow segment in segmentRows) {
      segmentsBySession
          .putIfAbsent(segment.sessionId, () => <SegmentRow>[])
          .add(segment);
    }

    return <LogExportItem>[
      for (final TypedResult row in sessionRows)
        LogExportItem(
          session: sessionFromRows(
            row.readTable(_db.sessions),
            segmentsBySession[row.readTable(_db.sessions).id] ??
                const <SegmentRow>[],
          ),
          planName: row.readTable(_db.plans).name,
          subjectName: row.readTableOrNull(_db.subjects)?.name,
        ),
    ];
  }
}
