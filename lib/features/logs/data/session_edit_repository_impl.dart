import 'package:drift/drift.dart';
import 'package:studymate/core/db/app_database.dart';
import 'package:studymate/core/db/converters.dart' as dbconv;
import 'package:studymate/core/db/tables.dart';
import 'package:studymate/core/domain/time/zone_rules.dart';
import 'package:studymate/core/id/new_id.dart' as ids;
import 'package:studymate/features/logs/domain/edit_models.dart';
import 'package:studymate/features/logs/domain/edit_rules.dart';
import 'package:studymate/features/logs/domain/manual_session_draft.dart';
import 'package:studymate/features/logs/domain/pending_undo.dart';
import 'package:studymate/features/logs/domain/session_edit_repository.dart';
import 'package:studymate/features/timer/data/session_mappers.dart';
import 'package:studymate/features/timer/data/session_target_validator.dart';
import 'package:studymate/features/timer/domain/segment.dart';
import 'package:studymate/features/timer/domain/session.dart' as domain;
import 'package:studymate/features/timer/domain/session_validator.dart';
import 'package:studymate/features/timer/domain/validation_error.dart';

/// A stored session row plus its segments in chronological order.
typedef _Loaded = ({SessionRow row, List<SegmentRow> segments});

/// A candidate range `[startMs, endMs]` to check against I6.
typedef _Range = ({int startMs, int endMs});

/// Drift-backed [SessionEditRepository] (ticket T-20).
///
/// Every write runs in one database transaction and re-reads the session
/// inside it, so the previous snapshot cannot race with another writer
/// (D14). [nowMs] and [newId] are injected so tests never use the real clock
/// or random ids (D15).
final class DriftSessionEditRepository implements SessionEditRepository {
  /// Creates the repository over [db].
  ///
  /// [nowMs] is the clock; [newId] generates ids for new segments; [zone]
  /// renders the `E_OVERLAP` message and defaults to the device zone.
  DriftSessionEditRepository(
    this._db,
    this._nowMs, {
    String Function()? newId,
    ZoneRules? zone,
  }) : _newId = newId ?? ids.newId,
       _zone = zone ?? const DeviceZone();

  final AppDatabase _db;
  final int Function() _nowMs;
  final String Function() _newId;
  final ZoneRules _zone;

  @override
  Future<SessionSnapshot?> getSnapshot(String sessionId) async {
    final SessionSnapshot? snapshot = await getSessionSnapshot(sessionId);
    return snapshot?.status == domain.SessionStatus.completed
        ? snapshot
        : null;
  }

  @override
  Future<SessionSnapshot?> getSessionSnapshot(String sessionId) async {
    final _Loaded? loaded = await _load(sessionId);
    return loaded == null ? null : _snapshotOf(loaded);
  }

  @override
  Future<domain.Session> createManualSession(ManualSessionDraft draft) {
    final int now = _nowMs();
    return _db.transaction(() async {
      final ManualSessionDraft normalized = draft.normalized();

      // Same validation order as TimerRepository.start: plan, subject, the
      // plan/subject relationship, then the time rules below.
      await _validateTarget(
        planId: normalized.planId,
        subjectId: normalized.subjectId,
      );
      final String? subjectId = normalized.subjectId;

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
  Future<EditOutcome> restoreSession(SessionSnapshot snapshot) async {
    final int now = _nowMs();
    try {
      return await _db.transaction(() async {
        _validateRestorable(snapshot);

        final _Loaded? stored = await _load(snapshot.id);
        if (stored != null &&
            stored.row.status != dbconv.SessionStatus.completed) {
          throw const SessionEditException(
            ValidationCode.eSessionNotCompleted,
          );
        }
        final SessionSnapshot? previous =
            stored == null ? null : _snapshotOf(stored);

        // I1: an active snapshot may come back only while no other session
        // is active; otherwise the user must finish or discard it first.
        if (snapshot.status != domain.SessionStatus.completed &&
            await _otherActiveSessionExists(snapshot.id)) {
          throw const SessionEditException(ValidationCode.eActiveExists);
        }

        // I7: the plan must exist and the subject must belong to it. A
        // vanished or mismatched owner is a world change, not a validation
        // failure the user can fix from the snackbar.
        final PlanRow? plan = await _plan(snapshot.planId);
        if (plan == null) {
          throw const UndoFailedException();
        }
        final String? subjectId = snapshot.subjectId;
        if (subjectId != null) {
          final SubjectRow? subject = await _subject(subjectId);
          if (subject == null || subject.planId != snapshot.planId) {
            throw const UndoFailedException();
          }
        }

        // I6: re-validate the restored range against current data. An active
        // snapshot's open last segment occupies up to now.
        final _Range range = _rangeOf(snapshot, now);
        final List<OccupiedRange> others = await _overlappingSessions(
          excludeId: snapshot.id,
          startMs: range.startMs,
          endMs: range.endMs,
        );
        final ValidationError? overlap = SessionValidator(_zone)
            .validateNoOverlap(
              segments: _segmentsOf(snapshot),
              others: <domain.Session>[
                for (final OccupiedRange other in others)
                  _rangeAsSession(other),
              ],
              nowMs: now,
              excludeSessionId: snapshot.id,
            );
        if (overlap != null) {
          final domain.Session? conflict = overlap.conflictingSession;
          throw SessionEditException(
            ValidationCode.eOverlap,
            conflict: conflict == null
                ? null
                : OccupiedRange(
                    sessionId: conflict.id,
                    startedAt: conflict.startedAt,
                    endedAt: conflict.endedAt,
                  ),
          );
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

        await _replaceSnapshotSegments(
          sessionId: snapshot.id,
          segments: snapshot.segments,
          now: now,
        );

        final _Loaded? saved = await _load(snapshot.id);
        if (saved == null) {
          throw StateError(
            'Session ${snapshot.id} disappeared during its own restore.',
          );
        }
        // Defensive post-check: I2, I3 and I4 must hold after the restore.
        sessionFromRows(saved.row, saved.segments);

        return EditOutcome(previous: previous, current: _snapshotOf(saved));
      });
    } on SessionEditException {
      rethrow;
    } on ArgumentError {
      rethrow;
    } on UndoFailedException {
      rethrow;
    } catch (_) {
      // The snapshot itself was valid; the write failed. The user cannot
      // repair this from the snackbar, so report the fixed copy.
      throw const UndoFailedException();
    }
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

  /// Deletes every segment of [sessionId] and inserts [segments] verbatim
  /// (Undo keeps the stored segment ids, T-23).
  Future<void> _replaceSnapshotSegments({
    required String sessionId,
    required List<SegmentSnapshot> segments,
    required int now,
  }) async {
    await (_db.delete(_db.sessionSegments)
          ..where((SessionSegments t) => t.sessionId.equals(sessionId)))
        .go();
    if (segments.isEmpty) return;

    await _db.batch((Batch batch) {
      batch.insertAll(_db.sessionSegments, <SessionSegmentsCompanion>[
        for (final SegmentSnapshot segment in segments)
          SessionSegmentsCompanion.insert(
            id: segment.id,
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
    return _overlappingSessions(
      excludeId: excludeId,
      startMs: minStart,
      endMs: maxEnd,
    );
  }

  /// Sessions that could overlap `[startMs, endMs]`, ordered by start then
  /// id. A null [excludeId] means "no session to ignore" (create flow).
  Future<List<OccupiedRange>> _overlappingSessions({
    required String? excludeId,
    required int startMs,
    required int endMs,
  }) async {
    if (startMs >= endMs) return const <OccupiedRange>[];

    final List<SessionRow> rows =
        await (_db.select(_db.sessions)
              ..where((Sessions t) {
              final Expression<bool> range =
                  t.startedAt.isSmallerThanValue(endMs) &
                  (t.endedAt.isNull() |
                      t.endedAt.isBiggerThanValue(startMs));
              return excludeId == null
                  ? range
                  : t.id.isNotValue(excludeId) & range;
            })
              ..orderBy([
                (Sessions t) => OrderingTerm.asc(t.startedAt),
                (Sessions t) => OrderingTerm.asc(t.id),
              ]))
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

  /// Whether a session other than [excludeId] is RUNNING or PAUSED (I1).
  Future<bool> _otherActiveSessionExists(String excludeId) async {
    final SessionRow? row =
        await (_db.select(_db.sessions)
              ..where(
                (Sessions t) =>
                    t.id.isNotValue(excludeId) &
                    (t.status.equals(
                          dbconv.SessionStatus.running.storedValue,
                        ) |
                        t.status.equals(
                          dbconv.SessionStatus.paused.storedValue,
                        )),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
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

  /// Wraps [SessionTargetValidator] in [SessionEditException] (the exception
  /// [SessionEditRepository.createManualSession] documents).
  Future<void> _validateTarget({
    required String planId,
    String? subjectId,
  }) async {
    try {
      await SessionTargetValidator.validate(
        db: _db,
        planId: planId,
        subjectId: subjectId,
      );
    } on SessionTargetError catch (e) {
      throw SessionEditException(e.code);
    }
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

  /// Maps a stored session of any status to an immutable snapshot.
  SessionSnapshot _snapshotOf(_Loaded loaded) {
    final SessionRow row = loaded.row;
    final List<SegmentSnapshot> segments = <SegmentSnapshot>[
      for (final SegmentRow segment in loaded.segments)
        SegmentSnapshot(
          id: segment.id,
          startAt: segment.startAt,
          endAt: segment.endAt,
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

  /// Rejects a snapshot that could never describe a stored session.
  ///
  /// Such a snapshot is a caller bug, not a world change, so it stays an
  /// [ArgumentError] instead of becoming an [UndoFailedException].
  void _validateRestorable(SessionSnapshot snapshot) {
    final List<SegmentSnapshot> segments = snapshot.segments;
    if (segments.isEmpty) {
      throw ArgumentError.value(
        snapshot.id,
        'snapshot.segments',
        'A session must keep at least one segment.',
      );
    }
    if (segments.first.startAt != snapshot.startedAt) {
      throw ArgumentError.value(
        snapshot.startedAt,
        'snapshot.startedAt',
        'startedAt must equal the first segment start.',
      );
    }
    bool openSeen = false;
    for (int i = 0; i < segments.length; i++) {
      final SegmentSnapshot segment = segments[i];
      final int? endAt = segment.endAt;
      if (endAt == null) {
        if (i != segments.length - 1) {
          throw ArgumentError.value(
            segment.id,
            'snapshot.segments',
            'Only the last segment may be open.',
          );
        }
        openSeen = true;
      } else if (endAt <= segment.startAt) {
        throw ArgumentError.value(
          segment.id,
          'snapshot.segments',
          'A closed segment must end after it starts.',
        );
      }
      if (i > 0) {
        final int? previousEnd = segments[i - 1].endAt;
        if (previousEnd == null || segment.startAt < previousEnd) {
          throw ArgumentError.value(
            segment.id,
            'snapshot.segments',
            'Segments must be chronological and not overlap.',
          );
        }
      }
    }
    final int? endedAt = snapshot.endedAt;
    switch (snapshot.status) {
      case domain.SessionStatus.completed:
        if (endedAt == null || openSeen || segments.last.endAt != endedAt) {
          throw ArgumentError.value(
            snapshot.status,
            'snapshot.status',
            'A COMPLETED snapshot needs a closed last segment ending at '
                'endedAt.',
          );
        }
      case domain.SessionStatus.paused:
        if (endedAt != null || openSeen) {
          throw ArgumentError.value(
            snapshot.status,
            'snapshot.status',
            'A PAUSED snapshot has no open segment and no end time.',
          );
        }
      case domain.SessionStatus.running:
        if (endedAt != null || !openSeen) {
          throw ArgumentError.value(
            snapshot.status,
            'snapshot.status',
            'A RUNNING snapshot has one open last segment and no end time.',
          );
        }
    }
  }

  /// The candidate range of [snapshot]; an open last segment ends at [nowMs].
  _Range _rangeOf(SessionSnapshot snapshot, int nowMs) {
    return (
      startMs: snapshot.segments.first.startAt,
      endMs: snapshot.segments.last.endAt ?? nowMs,
    );
  }

  /// [snapshot]'s segments as domain segments for [SessionValidator].
  List<Segment> _segmentsOf(SessionSnapshot snapshot) {
    return <Segment>[
      for (final SegmentSnapshot segment in snapshot.segments)
        Segment(
          id: segment.id,
          startAt: segment.startAt,
          endAt: segment.endAt,
        ),
    ];
  }

  /// A minimal session carrying only the range of [other], as required by
  /// [SessionValidator.validateNoOverlap].
  domain.Session _rangeAsSession(OccupiedRange other) {
    final int? endedAt = other.endedAt;
    return domain.Session(
      id: other.sessionId,
      planId: '',
      subjectId: null,
      startedAt: other.startedAt,
      endedAt: endedAt,
      status: endedAt == null
          ? domain.SessionStatus.running
          : domain.SessionStatus.completed,
      source: domain.SessionSource.timer,
      note: null,
      needsReview: false,
      createdAt: 0,
      updatedAt: 0,
      segments: const <Segment>[],
    );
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
