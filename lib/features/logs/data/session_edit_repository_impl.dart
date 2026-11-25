import 'package:drift/drift.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/db/tables.dart';
import 'package:studymates/core/id/new_id.dart' as ids;
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/edit_rules.dart';
import 'package:studymates/features/logs/domain/manual_session_draft.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/timer/data/session_mappers.dart';
import 'package:studymates/features/timer/domain/session.dart' as domain;
import 'package:studymates/features/timer/domain/validation_error.dart';

/// A stored session row plus its segments in chronological order.
typedef _Loaded = ({SessionRow row, List<SegmentRow> segments});

/// Drift-backed [SessionEditRepository] (ticket T-20).
///
/// Every write runs in one database transaction and re-reads the session
/// inside it, so the previous snapshot cannot race with another writer
/// (D14). [nowMs] and [newId] are injected so tests never use the real clock
/// or random ids (D15).
final class DriftSessionEditRepository implements SessionEditRepository {
  /// Creates the repository over [db].
  ///
  /// [nowMs] is the clock; [newId] generates ids for new segments.
  DriftSessionEditRepository(
    this._db,
    this._nowMs, {
    String Function()? newId,
  }) : _newId = newId ?? ids.newId;

  final AppDatabase _db;
  final int Function() _nowMs;
  final String Function() _newId;

  @override
  Future<SessionSnapshot?> getSnapshot(String sessionId) async {
    final _Loaded? loaded = await _load(sessionId);
    if (loaded == null) return null;
    if (loaded.row.status != dbconv.SessionStatus.completed) return null;
    return _snapshotOf(loaded);
  }

  @override
  Future<domain.Session> createManualSession(ManualSessionDraft draft) {
    final int now = _nowMs();
    return _db.transaction(() async {
      final ManualSessionDraft normalized = draft.normalized();

      final PlanRow? plan = await _plan(normalized.planId);
      if (plan == null) {
        throw const SessionEditException(ValidationCode.eNotFound);
      }
      final String? subjectId = normalized.subjectId;
      if (subjectId != null) {
        final SubjectRow? subject = await _subject(subjectId);
        if (subject == null) {
          throw const SessionEditException(ValidationCode.eNotFound);
        }
        if (subject.planId != normalized.planId) {
          throw const SessionEditException(
            ValidationCode.eSubjectPlanMismatch,
          );
        }
      }

      final List<EditedSegment> segments = <EditedSegment>[
        EditedSegment(
          startAt: normalized.startMs,
          endAt: normalized.endMs,
        ),
      ];
      final List<OccupiedRange> others = await _otherSessions(
        excludeId: null,
        segments: segments,
      );
      final EditValidationResult result = EditRules.validateManualSession(
        draft: normalized,
        nowMs: now,
        otherSessions: others,
      );
      if (result is EditInvalid) {
        throw SessionEditException(result.code, conflict: result.conflict);
      }
      final EditValid valid = result as EditValid;

      final String sessionId = _newId();
      final String segmentId = _newId();
      await _db.into(_db.sessions).insert(
        SessionsCompanion.insert(
          id: sessionId,
          planId: normalized.planId,
          subjectId: Value<String?>(subjectId),
          startedAt: valid.startedAt,
          endedAt: Value<int?>(valid.endedAt),
          status: dbconv.SessionStatus.completed,
          source: dbconv.SessionSource.manual,
          note: Value<String?>(valid.note),
          needsReview: const Value<bool>(false),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await _db.into(_db.sessionSegments).insert(
        SessionSegmentsCompanion.insert(
          id: segmentId,
          sessionId: sessionId,
          startAt: valid.startedAt,
          endAt: Value<int?>(valid.endedAt),
          createdAt: now,
          updatedAt: now,
        ),
      );

      final _Loaded? saved = await _load(sessionId);
      if (saved == null) {
        throw StateError(
          'Session $sessionId disappeared during its own transaction.',
        );
      }
      // Defensive post-check: I2, I3 and I4 must hold for the stored result.
      return sessionFromRows(saved.row, saved.segments);
    });
  }

  @override
  Future<OccupiedRange?> findOverlappingSession({
    required String sessionId,
    required int startMs,
    required int endMs,
    required int nowMs,
  }) async {
    final List<SessionRow> rows =
        await (_db.select(_db.sessions)
              ..where(
                (Sessions t) =>
                    t.id.equals(sessionId).not() &
                    t.startedAt.isSmallerThanValue(endMs),
              )
              ..orderBy([
                (Sessions t) => OrderingTerm.asc(t.startedAt),
                (Sessions t) => OrderingTerm.asc(t.id),
              ]))
            .get();

    for (final SessionRow row in rows) {
      final int otherEnd = row.endedAt ?? nowMs;
      if (startMs < otherEnd) {
        return OccupiedRange(
          sessionId: row.id,
          startedAt: row.startedAt,
          endedAt: row.endedAt,
        );
      }
    }
    return null;
  }

  @override
  Future<EditOutcome> saveEditedSession(SessionEditInput input) {
    final int now = _nowMs();
    return _db.transaction(() => _saveInTransaction(input, now));
  }

  @override
  Future<EditOutcome> mergeAdjacentSegments({
    required String sessionId,
    required int firstSegmentIndex,
  }) {
    final int now = _nowMs();
    return _db.transaction(() async {
      final _Loaded? loaded = await _load(sessionId);
      if (loaded == null) {
        throw const SessionEditException(ValidationCode.eNotFound);
      }
      if (loaded.row.status != dbconv.SessionStatus.completed) {
        throw const SessionEditException(ValidationCode.eSessionNotCompleted);
      }

      final List<EditedSegment> segments = <EditedSegment>[
        for (final SegmentRow row in loaded.segments)
          EditedSegment(
            id: row.id,
            startAt: row.startAt,
            endAt: _closedEnd(row),
          ),
      ];
      final List<EditedSegment> merged = EditRules.mergeAdjacent(
        segments,
        firstSegmentIndex,
      );

      return _saveInTransaction(
        SessionEditInput(
          sessionId: sessionId,
          planId: loaded.row.planId,
          subjectId: loaded.row.subjectId,
          note: loaded.row.note,
          segments: merged,
        ),
        now,
        loaded: loaded,
      );
    });
  }

  @override
  Future<EditOutcome> deleteSession(String sessionId) {
    return _db.transaction(() async {
      final _Loaded? loaded = await _load(sessionId);
      if (loaded == null) {
        throw const SessionEditException(ValidationCode.eNotFound);
      }
      if (loaded.row.status != dbconv.SessionStatus.completed) {
        throw const SessionEditException(ValidationCode.eSessionNotCompleted);
      }
      final SessionSnapshot previous = _snapshotOf(loaded);

      await (_db.delete(_db.sessions)
            ..where((Sessions t) => t.id.equals(sessionId)))
          .go();

      final List<SegmentRow> remaining =
          await (_db.select(_db.sessionSegments)
                ..where((SessionSegments t) => t.sessionId.equals(sessionId)))
              .get();
      if (remaining.isNotEmpty) {
        throw StateError(
          'Session $sessionId was deleted but its segments remain: '
          'PRAGMA foreign_keys is not enforcing CASCADE.',
        );
      }

      return EditOutcome(previous: previous);
    });
  }

  @override
  Future<EditOutcome> restoreSession(SessionSnapshot snapshot) {
    final int now = _nowMs();
    return _db.transaction(() async {
      _validateRestorable(snapshot);

      final _Loaded? stored = await _load(snapshot.id);
      if (stored != null &&
          stored.row.status != dbconv.SessionStatus.completed) {
        throw const SessionEditException(ValidationCode.eSessionNotCompleted);
      }
      final SessionSnapshot? previous =
          stored == null ? null : _snapshotOf(stored);

      final PlanRow? plan = await _plan(snapshot.planId);
      if (plan == null) {
        throw const SessionEditException(ValidationCode.eNotFound);
      }
      final String? subjectId = snapshot.subjectId;
      if (subjectId != null) {
        final SubjectRow? subject = await _subject(subjectId);
        if (subject == null) {
          throw const SessionEditException(ValidationCode.eNotFound);
        }
        if (subject.planId != snapshot.planId) {
          throw const SessionEditException(
            ValidationCode.eSubjectPlanMismatch,
          );
        }
      }

      final List<EditedSegment> segments = <EditedSegment>[
        for (final SegmentSnapshot segment in snapshot.segments)
          EditedSegment(
            id: segment.id,
            startAt: segment.startAt,
            endAt: segment.endAt,
          ),
      ];
      final List<OccupiedRange> others = await _otherSessions(
        excludeId: snapshot.id,
        segments: segments,
      );
      final EditValidationResult result = EditRules.validate(
        segments: segments,
        nowMs: now,
        otherSessions: others,
        note: snapshot.note,
      );
      if (result is EditInvalid) {
        throw SessionEditException(result.code, conflict: result.conflict);
      }

      await _db.into(_db.sessions).insertOnConflictUpdate(
        SessionsCompanion(
          id: Value<String>(snapshot.id),
          planId: Value<String>(snapshot.planId),
          subjectId: Value<String?>(snapshot.subjectId),
          startedAt: Value<int>(snapshot.startedAt),
          endedAt: Value<int?>(snapshot.endedAt),
          status: Value<dbconv.SessionStatus>(_dbStatus(snapshot.status)),
          source: Value<dbconv.SessionSource>(_dbSource(snapshot.source)),
          note: Value<String?>(snapshot.note),
          needsReview: Value<bool>(snapshot.needsReview),
          createdAt: Value<int>(snapshot.createdAt),
          updatedAt: Value<int>(snapshot.updatedAt),
        ),
      );

      await _replaceSegments(
        sessionId: snapshot.id,
        segments: segments,
        now: now,
      );

      final _Loaded? saved = await _load(snapshot.id);
      if (saved == null) {
        throw StateError(
          'Session ${snapshot.id} disappeared during its own restore.',
        );
      }
      sessionFromRows(saved.row, saved.segments);

      return EditOutcome(previous: previous, current: snapshot);
    });
  }

  /// Shared save/merge pipeline; runs inside an open transaction.
  Future<EditOutcome> _saveInTransaction(
    SessionEditInput input,
    int now, {
    _Loaded? loaded,
  }) async {
    final _Loaded? current = loaded ?? await _load(input.sessionId);
    if (current == null) {
      throw const SessionEditException(ValidationCode.eNotFound);
    }
    if (current.row.status != dbconv.SessionStatus.completed) {
      throw const SessionEditException(ValidationCode.eSessionNotCompleted);
    }
    final SessionSnapshot previous = _snapshotOf(current);

    final PlanRow? plan = await _plan(input.planId);
    if (plan == null) {
      throw const SessionEditException(ValidationCode.eNotFound);
    }
    final String? subjectId = input.subjectId;
    if (subjectId != null) {
      final SubjectRow? subject = await _subject(subjectId);
      if (subject == null) {
        throw const SessionEditException(ValidationCode.eNotFound);
      }
      if (subject.planId != input.planId) {
        throw const SessionEditException(ValidationCode.eSubjectPlanMismatch);
      }
    }

    final List<OccupiedRange> others = await _otherSessions(
      excludeId: input.sessionId,
      segments: input.segments,
    );
    final EditValidationResult result = EditRules.validate(
      segments: input.segments,
      nowMs: now,
      otherSessions: others,
      note: input.note,
    );
    if (result is EditInvalid) {
      throw SessionEditException(result.code, conflict: result.conflict);
    }
    final EditValid valid = result as EditValid;

    await (_db.update(_db.sessions)
          ..where((Sessions t) => t.id.equals(input.sessionId)))
        .write(
          SessionsCompanion(
            planId: Value<String>(input.planId),
            subjectId: Value<String?>(subjectId),
            startedAt: Value<int>(valid.startedAt),
            endedAt: Value<int?>(valid.endedAt),
            note: Value<String?>(valid.note),
            needsReview: const Value<bool>(false),
            updatedAt: Value<int>(now),
          ),
        );

    await _replaceSegments(
      sessionId: input.sessionId,
      segments: valid.segments,
      now: now,
    );

    final _Loaded? saved = await _load(input.sessionId);
    if (saved == null) {
      throw StateError(
        'Session ${input.sessionId} disappeared during its own transaction.',
      );
    }
    // Defensive post-check: I2, I3 and I4 must hold for the stored result.
    sessionFromRows(saved.row, saved.segments);

    return EditOutcome(previous: previous, current: _snapshotOf(saved));
  }

  /// Deletes every segment of [sessionId] and inserts [segments].
  Future<void> _replaceSegments({
    required String sessionId,
    required List<EditedSegment> segments,
    required int now,
  }) async {
    await (_db.delete(_db.sessionSegments)
          ..where((SessionSegments t) => t.sessionId.equals(sessionId)))
        .go();
    if (segments.isEmpty) return;

    await _db.batch((Batch batch) {
      batch.insertAll(_db.sessionSegments, <SessionSegmentsCompanion>[
        for (final EditedSegment segment in segments)
          SessionSegmentsCompanion.insert(
            id: segment.id ?? _newId(),
            sessionId: sessionId,
            startAt: segment.startAt,
            endAt: Value<int?>(segment.endAt),
            createdAt: now,
            updatedAt: now,
          ),
      ]);
    });
  }

  /// Other sessions that could overlap [segments] (I6 candidate filter).
  Future<List<OccupiedRange>> _otherSessions({
    required String? excludeId,
    required List<EditedSegment> segments,
  }) async {
    if (segments.isEmpty) return const <OccupiedRange>[];

    int minStart = segments.first.startAt;
    int maxEnd = segments.first.endAt;
    for (final EditedSegment segment in segments) {
      if (segment.startAt < minStart) minStart = segment.startAt;
      if (segment.endAt > maxEnd) maxEnd = segment.endAt;
    }

    final List<SessionRow> rows =
        await (_db.select(_db.sessions)
              ..where((Sessions t) {
              final Expression<bool> range =
                  t.startedAt.isSmallerThanValue(maxEnd) &
                  (t.endedAt.isNull() |
                      t.endedAt.isBiggerThanValue(minStart));
              // A null excludeId means "no session to ignore" (create flow).
              return excludeId == null
                  ? range
                  : t.id.isNotValue(excludeId) & range;
            }))
            .get();

    return <OccupiedRange>[
      for (final SessionRow row in rows)
        OccupiedRange(
          sessionId: row.id,
          startedAt: row.startedAt,
          endedAt: row.endedAt,
        ),
    ];
  }

  /// Loads [sessionId] with its segments ordered by start (null if missing).
  Future<_Loaded?> _load(String sessionId) async {
    final SessionRow? row =
        await (_db.select(_db.sessions)
              ..where((Sessions t) => t.id.equals(sessionId)))
            .getSingleOrNull();
    if (row == null) return null;

    final List<SegmentRow> segments =
        await (_db.select(_db.sessionSegments)
              ..where((SessionSegments t) => t.sessionId.equals(sessionId))
              ..orderBy(<OrderingTerm Function(SessionSegments)>[
                (SessionSegments t) => OrderingTerm.asc(t.startAt),
                (SessionSegments t) => OrderingTerm.asc(t.id),
              ]))
            .get();
    return (row: row, segments: segments);
  }

  Future<PlanRow?> _plan(String planId) {
    return (_db.select(_db.plans)
          ..where((Plans t) => t.id.equals(planId)))
        .getSingleOrNull();
  }

  Future<SubjectRow?> _subject(String subjectId) {
    return (_db.select(_db.subjects)
          ..where((Subjects t) => t.id.equals(subjectId)))
        .getSingleOrNull();
  }

  /// Maps a stored completed session to an immutable snapshot.
  SessionSnapshot _snapshotOf(_Loaded loaded) {
    final SessionRow row = loaded.row;
    final List<SegmentSnapshot> segments = <SegmentSnapshot>[
      for (final SegmentRow segment in loaded.segments)
        SegmentSnapshot(
          id: segment.id,
          startAt: segment.startAt,
          endAt: _closedEnd(segment),
        ),
    ];
    return SessionSnapshot(
      id: row.id,
      planId: row.planId,
      subjectId: row.subjectId,
      startedAt: row.startedAt,
      endedAt: row.endedAt,
      status: _domainStatus(row.status),
      source: _domainSource(row.source),
      note: row.note,
      needsReview: row.needsReview,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      segments: segments,
    );
  }

  /// The end of a stored segment; a completed session never has an open one.
  int _closedEnd(SegmentRow row) {
    final int? end = row.endAt;
    if (end == null) {
      throw StateError('Segment ${row.id} of session ${row.sessionId} is open.');
    }
    return end;
  }

  void _validateRestorable(SessionSnapshot snapshot) {
    if (snapshot.status != domain.SessionStatus.completed) {
      throw ArgumentError.value(
        snapshot.status,
        'snapshot.status',
        'Only a COMPLETED snapshot can be restored.',
      );
    }
    if (snapshot.segments.isEmpty) {
      throw ArgumentError.value(
        snapshot.id,
        'snapshot.segments',
        'A session must keep at least one segment.',
      );
    }
    if (snapshot.endedAt == null) {
      throw ArgumentError.value(
        snapshot.id,
        'snapshot.endedAt',
        'A COMPLETED snapshot must have an end time.',
      );
    }
  }

  domain.SessionStatus _domainStatus(dbconv.SessionStatus status) {
    return switch (status) {
      dbconv.SessionStatus.running => domain.SessionStatus.running,
      dbconv.SessionStatus.paused => domain.SessionStatus.paused,
      dbconv.SessionStatus.completed => domain.SessionStatus.completed,
    };
  }

  dbconv.SessionStatus _dbStatus(domain.SessionStatus status) {
    return switch (status) {
      domain.SessionStatus.running => dbconv.SessionStatus.running,
      domain.SessionStatus.paused => dbconv.SessionStatus.paused,
      domain.SessionStatus.completed => dbconv.SessionStatus.completed,
    };
  }

  domain.SessionSource _domainSource(dbconv.SessionSource source) {
    return switch (source) {
      dbconv.SessionSource.timer => domain.SessionSource.timer,
      dbconv.SessionSource.manual => domain.SessionSource.manual,
    };
  }

  dbconv.SessionSource _dbSource(domain.SessionSource source) {
    return switch (source) {
      domain.SessionSource.timer => dbconv.SessionSource.timer,
      domain.SessionSource.manual => dbconv.SessionSource.manual,
    };
  }
}
