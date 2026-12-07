import 'package:drift/drift.dart';
import 'package:studymate/core/db/app_database.dart';
import 'package:studymate/core/db/converters.dart' as dbconv;
import 'package:studymate/core/id/new_id.dart';
import 'package:studymate/core/time/clock.dart';
import 'package:studymate/features/plans/domain/repository_exception.dart';
import 'package:studymate/features/settings/domain/settings_repository.dart';
import 'package:studymate/features/timer/data/session_mappers.dart';
import 'package:studymate/features/timer/data/session_target_validator.dart';
import 'package:studymate/features/timer/domain/session.dart' as domain;
import 'package:studymate/features/timer/domain/subject_selection.dart';
import 'package:studymate/features/timer/domain/timer_exceptions.dart';
import 'package:studymate/features/timer/domain/timer_repository.dart';
import 'package:studymate/features/timer/domain/timer_transitions.dart';
import 'package:studymate/features/timer/domain/validation_error.dart';

/// Drift-backed [TimerRepository].
///
/// Streams use a sessions+session_segments join and re-emit when either table
/// changes. These streams do not cross isolates (handled in T-18).
class DriftTimerRepository implements TimerRepository {
  DriftTimerRepository(
    this._db,
    this._settings,
    this._clock, {
    String Function()? idGenerator,
  }) : _newId = idGenerator ?? newId;

  final AppDatabase _db;
  final SettingsRepository _settings;
  final Clock _clock;
  final String Function() _newId;

  @override
  Future<domain.Session> start({
    required String planId,
    String? subjectId,
  }) async {
    final now = _clock();
    return _db.transaction(() async {
      // Shared validation order (see [SessionTargetValidator]): plan, subject,
      // plan/subject relationship, and only then the active-session and
      // time-conflict rules. Manual create uses the same order.
      await _validateTarget(planId, subjectId);

      // I1: rejected while another session is active or paused.
      final active = await _loadActiveSessionInTx();
      final sessionId = _newId();
      final segmentId = _newId();
      final next = applyStart(
        id: sessionId,
        planId: planId,
        subjectId: subjectId,
        segmentId: segmentId,
        now: now,
        active: active,
      );

      // I6: no completed session has started_at <= now < ended_at.
      final overlappingCompleted =
          await (_db.select(_db.sessions)..where(
                (s) =>
                    s.status.equals(
                      dbconv.SessionStatus.completed.storedValue,
                    ) &
                    s.startedAt.isSmallerOrEqualValue(now) &
                    s.endedAt.isBiggerThanValue(now),
              ))
              .get();
      if (overlappingCompleted.isNotEmpty) {
        throw RepositoryException(
          ValidationCode.eOverlap,
          ValidationCode.eOverlap.template,
        );
      }

      await _db.into(_db.sessions).insert(sessionToCompanion(next));
      await _db
          .into(_db.sessionSegments)
          .insert(
            segmentToCompanion(next.segments.single, sessionId, nowMs: now),
          );

      // Settings writes in same DB transaction zone (same AppDatabase).
      await _settings.setLastUsed(planId: planId, subjectId: subjectId);

      final persisted = await _loadSessionByIdInTx(sessionId);
      if (persisted == null) {
        throw StateError('Started session $sessionId could not be re-read.');
      }
      return persisted;
    });
  }

  @override
  Future<domain.Session> pause() async {
    final now = _clock();
    return _db.transaction(() async {
      final current = await _loadActiveSessionInTx();
      if (current == null) {
        throw const InvalidTransitionException(from: 'none', action: 'pause');
      }
      final next = applyPause(current, now);
      await _persistTransition(current, next, now: now);
      final persisted = await _loadSessionByIdInTx(current.id);
      return persisted!;
    });
  }

  @override
  Future<domain.Session> resume() async {
    final now = _clock();
    return _db.transaction(() async {
      final current = await _loadActiveSessionInTx();
      if (current == null) {
        throw const InvalidTransitionException(from: 'none', action: 'resume');
      }
      final newSegmentId = current.status == domain.SessionStatus.paused
          ? _newId()
          : 'unused-segment-id';
      final next = applyResume(current, now, newSegmentId: newSegmentId);
      await _persistTransition(
        current,
        next,
        now: now,
        insertedSegmentId: newSegmentId,
      );
      final persisted = await _loadSessionByIdInTx(current.id);
      return persisted!;
    });
  }

  @override
  Future<domain.Session> stop({
    int? stopAtMs,
    int? stopAt,
    String? note,
    PlanSubjectSelection? selection,
  }) async {
    final now = _clock();
    final stopInstant = stopAtMs ?? stopAt;
    if (stopInstant == null) {
      throw ArgumentError('A stop instant is required.');
    }
    return _db.transaction(() async {
      final current = await _loadActiveSessionInTx();
      if (current == null) {
        throw const InvalidTransitionException(from: 'none', action: 'stop');
      }
      if (selection != null) {
        final plan = await (_db.select(
          _db.plans,
        )..where((row) => row.id.equals(selection.planId))).getSingleOrNull();
        if (plan == null) {
          throw RepositoryException(
            ValidationCode.eNotFound,
            'Plan not found.',
          );
        }
        if (selection.subjectId != null) {
          final subject =
              await (_db.select(_db.subjects)
                    ..where((row) => row.id.equals(selection.subjectId!)))
                  .getSingleOrNull();
          if (subject == null) {
            throw RepositoryException(
              ValidationCode.eNotFound,
              'Subject not found.',
            );
          }
          if (subject.planId != selection.planId) {
            throw ArgumentError(
              'Subject ${selection.subjectId} does not belong to plan ${selection.planId} (I7).',
            );
          }
        }
      }
      final next = applyStop(
        current,
        stopAt: stopInstant,
        now: now,
        note: note,
      );
      final updated = selection == null
          ? next
          : next.copyWith(
              planId: selection.planId,
              subjectId: selection.subjectId,
            );
      await _persistTransition(current, updated, now: now, note: note);
      if (selection != null &&
          (selection.planId != current.planId ||
              selection.subjectId != current.subjectId)) {
        await _settings.setLastUsed(
          planId: selection.planId,
          subjectId: selection.subjectId,
        );
      }
      final persisted = await _loadSessionByIdInTx(current.id);
      return persisted!;
    });
  }

  @override
  Future<void> discard() async {
    final now = _clock();
    return _db.transaction(() async {
      final current = await _loadActiveSessionInTx();
      if (current == null) {
        throw const InvalidTransitionException(from: 'none', action: 'discard');
      }
      requireDiscardable(current);
      await (_db.delete(
        _db.sessions,
      )..where((s) => s.id.equals(current.id))).go();
      // Segments removed by FK cascade (PRAGMA foreign_keys = ON).
      final _ = now;
    });
  }

  /// Wraps [SessionTargetValidator] in [RepositoryException] (the exception
  /// [TimerRepository.start] documents).
  Future<void> _validateTarget(String planId, String? subjectId) async {
    try {
      await SessionTargetValidator.validate(
        db: _db,
        planId: planId,
        subjectId: subjectId,
      );
    } on SessionTargetError catch (e) {
      throw RepositoryException(e.code, e.code.template);
    }
  }

  Future<void> _persistTransition(
    domain.Session before,
    domain.Session after, {
    required int now,
    String? insertedSegmentId,
    String? note,
  }) async {
    final sessionUpdate = SessionsCompanion(
      status: Value(dbStatusOf(after.status)),
      endedAt: Value(after.endedAt),
      note: Value(after.note),
      updatedAt: Value(now),
    );

    if (before.status == domain.SessionStatus.running &&
        after.status == domain.SessionStatus.paused) {
      final closed = after.segments.last;
      await (_db.update(
        _db.sessionSegments,
      )..where((seg) => seg.id.equals(closed.id))).write(
        SessionSegmentsCompanion(
          endAt: Value(closed.endAt),
          updatedAt: Value(now),
        ),
      );
    } else if (before.status == domain.SessionStatus.paused &&
        after.status == domain.SessionStatus.running) {
      final segId = insertedSegmentId ?? after.segments.last.id;
      final seg = after.segments.lastWhere((s) => s.id == segId);
      await _db
          .into(_db.sessionSegments)
          .insert(segmentToCompanion(seg, after.id, nowMs: now));
    } else if (before.status == domain.SessionStatus.running &&
        after.status == domain.SessionStatus.completed) {
      final closed = after.segments.last;
      await (_db.update(
        _db.sessionSegments,
      )..where((seg) => seg.id.equals(closed.id))).write(
        SessionSegmentsCompanion(
          endAt: Value(closed.endAt),
          updatedAt: Value(now),
        ),
      );
    }
    // PAUSED -> COMPLETED: segments unchanged.

    await (_db.update(
      _db.sessions,
    )..where((s) => s.id.equals(after.id))).write(sessionUpdate);
  }

  Future<domain.Session?> _loadActiveSessionInTx() async {
    final rows = await _querySessionsWithSegments(
      where: (s, seg) =>
          s.status.equals(dbconv.SessionStatus.running.storedValue) |
          s.status.equals(dbconv.SessionStatus.paused.storedValue),
    ).get();
    final sessions = groupJoinRows(_mapJoinedRows(rows));
    if (sessions.isEmpty) return null;
    if (sessions.length > 1) {
      throw StateError(
        'Invariant I1 violated: multiple active sessions found.',
      );
    }
    return sessions.single;
  }

  Future<domain.Session?> _loadSessionByIdInTx(String id) async {
    final rows = await _querySessionsWithSegments(
      where: (s, seg) => s.id.equals(id),
    ).get();
    final sessions = groupJoinRows(_mapJoinedRows(rows));
    if (sessions.isEmpty) return null;
    return sessions.single;
  }

  List<({SessionRow session, SegmentRow? segment})> _mapJoinedRows(
    List<TypedResult> rows,
  ) {
    return rows
        .map(
          (row) => (
            session: row.readTable(_db.sessions),
            segment: row.readTableOrNull(_db.sessionSegments),
          ),
        )
        .toList();
  }

  JoinedSelectStatement<HasResultSet, dynamic> _querySessionsWithSegments({
    Expression<bool> Function($SessionsTable s, $SessionSegmentsTable seg)?
    where,
  }) {
    final query = _db.select(_db.sessions).join([
      leftOuterJoin(
        _db.sessionSegments,
        _db.sessionSegments.sessionId.equalsExp(_db.sessions.id),
      ),
    ]);
    if (where != null) {
      query.where(where(_db.sessions, _db.sessionSegments));
    }
    return query;
  }

  Stream<List<({SessionRow session, SegmentRow? segment})>> _watchJoined(
    Expression<bool> Function($SessionsTable s, $SessionSegmentsTable seg)
    where,
  ) {
    final query = _db.select(_db.sessions).join([
      leftOuterJoin(
        _db.sessionSegments,
        _db.sessionSegments.sessionId.equalsExp(_db.sessions.id),
      ),
    ])..where(where(_db.sessions, _db.sessionSegments));

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => (
              session: row.readTable(_db.sessions),
              segment: row.readTableOrNull(_db.sessionSegments),
            ),
          )
          .toList(),
    );
  }

  @override
  Stream<domain.Session?> watchActiveSession() {
    return _watchJoined(
      (s, seg) =>
          s.status.equals(dbconv.SessionStatus.running.storedValue) |
          s.status.equals(dbconv.SessionStatus.paused.storedValue),
    ).map((rows) {
      final sessions = groupJoinRows(rows);
      if (sessions.isEmpty) return null;
      if (sessions.length > 1) {
        throw StateError(
          'Invariant I1 violated: multiple active sessions found.',
        );
      }
      return sessions.single;
    });
  }

  @override
  Future<List<domain.Session>> completedSessionsStartedBetween(
    int fromMs,
    int toMs,
  ) async {
    final rows =
        await (_db.select(_db.sessions).join([
              leftOuterJoin(
                _db.sessionSegments,
                _db.sessionSegments.sessionId.equalsExp(_db.sessions.id),
              ),
            ])..where(
              _db.sessions.status.equals(
                    dbconv.SessionStatus.completed.storedValue,
                  ) &
                  _db.sessions.startedAt.isBiggerOrEqualValue(fromMs) &
                  _db.sessions.startedAt.isSmallerThanValue(toMs),
            ))
            .get();
    final mapped = rows
        .map(
          (row) => (
            session: row.readTable(_db.sessions),
            segment: row.readTableOrNull(_db.sessionSegments),
          ),
        )
        .toList();
    return groupJoinRows(mapped);
  }

  @override
  Stream<List<domain.Session>> watchCompletedSessionsStartedBetween(
    int fromMs,
    int toMs,
  ) {
    return _watchJoined(
      (s, seg) =>
          s.status.equals(dbconv.SessionStatus.completed.storedValue) &
          s.startedAt.isBiggerOrEqualValue(fromMs) &
          s.startedAt.isSmallerThanValue(toMs),
    ).map(groupJoinRows);
  }

  @override
  Stream<List<SubjectSelection>> watchRecentSelections({int limit = 30}) {
    // One row per (plan_id, subject_id): a null subject_id is its own group,
    // which is exactly the "No subject" pair. MAX(started_at) is the ordering
    // key; invalid pairs (archived or missing plan/subject) are filtered out by
    // the picker logic, not here.
    final query = _db.customSelect(
      'SELECT plan_id, subject_id, MAX(started_at) AS last_started '
      'FROM sessions '
      'GROUP BY plan_id, subject_id '
      'ORDER BY last_started DESC '
      'LIMIT ?',
      variables: [Variable.withInt(limit)],
      readsFrom: {_db.sessions},
    );

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => SubjectSelection(
              planId: row.read<String>('plan_id'),
              subjectId: row.readNullable<String>('subject_id'),
            ),
          )
          .toList(),
    );
  }
}

dbconv.SessionStatus dbStatusOf(domain.SessionStatus status) {
  return switch (status) {
    domain.SessionStatus.running => dbconv.SessionStatus.running,
    domain.SessionStatus.paused => dbconv.SessionStatus.paused,
    domain.SessionStatus.completed => dbconv.SessionStatus.completed,
  };
}
