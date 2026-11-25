import 'package:drift/drift.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as dbconv;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/recovery/domain/auto_stop.dart';
import 'package:studymates/features/recovery/domain/recovery_repository.dart';
import 'package:studymates/features/recovery/domain/recovery_rules.dart';
import 'package:studymates/features/settings/domain/app_settings.dart';
import 'package:studymates/features/settings/domain/settings_repository.dart';
import 'package:studymates/features/timer/data/session_mappers.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

/// Drift-backed [RecoveryRepository] (ticket T-25).
///
/// Every write runs in one database transaction and re-reads the session
/// inside it, so a concurrent stop, discard or second tap cannot overwrite a
/// finished session. The clock, zone and settings repository are injected;
/// nothing here reads the device clock or zone directly.
final class DriftRecoveryRepository implements RecoveryRepository {
  /// Creates the repository over [db].
  ///
  /// [settings] supplies `day_start_minutes` for the study-day outcome;
  /// [clock] is the injected time source; [zone] renders the study day and
  /// defaults to the device zone.
  DriftRecoveryRepository(
    this._db,
    this._settings,
    this._clock, {
    ZoneRules? zone,
  }) : _zone = zone ?? const DeviceZone();

  final AppDatabase _db;
  final SettingsRepository _settings;
  final Clock _clock;
  final ZoneRules _zone;

  @override
  Stream<RecoverySessionDetails?> watch(String sessionId) {
    // `COUNT(*)` always returns one row, so the stream emits immediately for
    // a missing session too. Reading both tables re-emits after segment-only
    // writes as well as header changes.
    final query = _db.customSelect(
      'SELECT COUNT(*) AS session_count FROM sessions',
      readsFrom: {_db.sessions, _db.sessionSegments},
    );
    return query.watch().asyncMap((_) => _loadDetails(sessionId));
  }

  @override
  Future<RecoveryOutcome> recover(String sessionId, int endAt) async {
    final int now = _clock();
    return _db.transaction(() async {
      final Session? current = await _loadSession(sessionId);
      if (current == null) {
        throw const RecoveryException(ValidationCode.eNotFound);
      }
      final List<OccupiedRange> others = await _otherRanges(sessionId);
      final RecoveryResult result = RecoveryRules.plan(
        status: current.status,
        segments: current.segments,
        startedAt: current.startedAt,
        endAt: endAt,
        now: now,
        others: others,
      );
      if (result is RecoveryRejected) {
        throw RecoveryException(result.code, conflict: result.conflict);
      }
      final RecoveryPlanned plan = result as RecoveryPlanned;

      for (final Segment segment in plan.droppedSegments) {
        await (_db.delete(
          _db.sessionSegments,
        )..where((row) => row.id.equals(segment.id))).go();
      }
      for (final Segment segment in plan.changedSegments) {
        await (_db.update(
          _db.sessionSegments,
        )..where((row) => row.id.equals(segment.id))).write(
          SessionSegmentsCompanion(
            endAt: Value<int?>(segment.endAt),
            updatedAt: Value<int>(now),
          ),
        );
      }
      await (_db.update(
        _db.sessions,
      )..where((row) => row.id.equals(sessionId))).write(
        SessionsCompanion(
          status: const Value<dbconv.SessionStatus>(
            dbconv.SessionStatus.completed,
          ),
          endedAt: Value<int?>(plan.endedAt),
          updatedAt: Value<int>(now),
        ),
      );

      // Final in-transaction re-check (I2, I3, I4). Any mismatch throws and
      // rolls the whole transaction back.
      final Session? persisted = await _loadSession(sessionId);
      if (persisted == null) {
        throw StateError('Recovered session $sessionId disappeared.');
      }
      _assertRecovered(persisted, current, plan);

      final AppSettings settings = await _settings.read();
      final DateOnly studyDay = StudyDay.studyDayOf(
        current.startedAt,
        settings.dayStartMinutes,
        _zone,
      );
      return RecoveryOutcome(
        durationMs: plan.durationMs,
        endedAt: plan.endedAt,
        studyDay: studyDay,
      );
    });
  }

  @override
  Future<AutoStopResult> autoStopExpiredSession({
    required int autoStopHours,
  }) async {
    final int now = _clock();
    return _db.transaction(() async {
      final Session? current = await _loadActiveSession();
      if (current == null) return const AutoStopNotApplied();
      final int? closeAt = autoStopCloseAt(
        session: current,
        nowMs: now,
        autoStopHours: autoStopHours,
      );
      if (closeAt == null) return const AutoStopNotApplied();

      final Segment open = current.segments.last;
      await (_db.update(
        _db.sessionSegments,
      )..where((row) => row.id.equals(open.id))).write(
        SessionSegmentsCompanion(
          endAt: Value<int?>(closeAt),
          updatedAt: Value<int>(now),
        ),
      );
      await (_db.update(
        _db.sessions,
      )..where((row) => row.id.equals(current.id))).write(
        SessionsCompanion(
          status: const Value<dbconv.SessionStatus>(
            dbconv.SessionStatus.completed,
          ),
          endedAt: Value<int?>(closeAt),
          needsReview: const Value<bool>(true),
          updatedAt: Value<int>(now),
        ),
      );

      // In-transaction re-check of I2/I3/I4 and I6. Any mismatch throws and
      // rolls the whole write back.
      final Session? persisted = await _loadSession(current.id);
      if (persisted == null) {
        throw StateError('Auto-stopped session ${current.id} disappeared.');
      }
      await _assertAutoStopped(persisted, current, closeAt, now);
      return AutoStopApplied(sessionId: persisted.id, endedAtMs: closeAt);
    });
  }

  @override
  Future<void> discard(String sessionId) {
    return _db.transaction(() async {
      final Session? current = await _loadSession(sessionId);
      if (current == null) {
        throw const RecoveryException(ValidationCode.eNotFound);
      }
      if (current.status == SessionStatus.completed) {
        throw const RecoveryException(ValidationCode.eSessionNotActive);
      }
      await (_db.delete(
        _db.sessions,
      )..where((row) => row.id.equals(sessionId))).go();
      // Segments are removed by the FK cascade.
    });
  }

  Future<RecoverySessionDetails?> _loadDetails(String sessionId) async {
    final Session? session = await _loadSession(sessionId);
    if (session == null || session.status == SessionStatus.completed) {
      return null;
    }
    final PlanRow? plan = await _plan(session.planId);
    if (plan == null) {
      throw StateError('Plan ${session.planId} of ${session.id} is missing.');
    }
    SubjectRow? subject;
    final String? subjectId = session.subjectId;
    if (subjectId != null) subject = await _subject(subjectId);
    return RecoverySessionDetails(
      session: session,
      planName: plan.name,
      planColorArgb: plan.color,
      subjectName: subject?.name,
      subjectColorArgb: subject?.color,
      others: await _otherRanges(sessionId),
    );
  }

  /// Loads one session with its segments, or null when it does not exist.
  Future<Session?> _loadSession(String sessionId) async {
    final List<TypedResult> rows = await (_db.select(_db.sessions).join([
      leftOuterJoin(
        _db.sessionSegments,
        _db.sessionSegments.sessionId.equalsExp(_db.sessions.id),
      ),
    ])..where(_db.sessions.id.equals(sessionId))).get();
    if (rows.isEmpty) return null;
    final List<SegmentRow> segments = <SegmentRow>[
      for (final TypedResult row in rows)
        if (row.readTableOrNull(_db.sessionSegments) case final SegmentRow s)
          s,
    ];
    return sessionFromRows(rows.first.readTable(_db.sessions), segments);
  }

  /// Loads the one RUNNING/PAUSED session with its segments, or null.
  Future<Session?> _loadActiveSession() async {
    final List<SessionRow> rows = await (_db.select(_db.sessions)
          ..where(
            (row) =>
                row.status.equals(dbconv.SessionStatus.running.storedValue) |
                row.status.equals(dbconv.SessionStatus.paused.storedValue),
          )
          ..limit(1))
        .get();
    if (rows.isEmpty) return null;
    return _loadSession(rows.first.id);
  }

  /// Verifies the auto-stop write against I2, I3, I4 and I6.
  Future<void> _assertAutoStopped(
    Session persisted,
    Session before,
    int closeAt,
    int now,
  ) async {
    if (persisted.status != SessionStatus.completed) {
      throw StateError('Auto-stopped ${persisted.id} is not COMPLETED.');
    }
    if (persisted.endedAt != closeAt) {
      throw StateError('Auto-stopped endedAt differs from the close instant.');
    }
    if (persisted.startedAt != before.startedAt) {
      throw StateError('Auto-stop changed startedAt.');
    }
    if (!persisted.needsReview) {
      throw StateError('Auto-stopped ${persisted.id} is not needs_review.');
    }
    if (persisted.segments.length != before.segments.length) {
      throw StateError('Auto-stop changed the segment count.');
    }
    if (persisted.segments.first.startAt != before.startedAt ||
        persisted.segments.first.endAt == null) {
      throw StateError('Auto-stopped segment bounds differ from I4.');
    }
    int previousEnd = 0;
    for (int i = 0; i < persisted.segments.length; i++) {
      final Segment segment = persisted.segments[i];
      if (segment.isOpen) {
        throw StateError('Auto-stopped ${persisted.id} still has an open segment.');
      }
      final int end = segment.endAt!;
      if (end <= segment.startAt) {
        throw StateError('Auto-stopped segment is not positive (I2).');
      }
      if (i > 0 && segment.startAt < previousEnd) {
        throw StateError('Auto-stopped segments overlap (I2).');
      }
      previousEnd = end;
    }
    if (persisted.segments.last.endAt != closeAt) {
      throw StateError('Auto-stopped last segment does not end at closeAt.');
    }
    final List<OccupiedRange> others = await _otherRanges(persisted.id);
    for (final OccupiedRange other in others) {
      final int otherEnd = other.endedAt ?? now;
      if (other.startedAt < closeAt && persisted.startedAt < otherEnd) {
        throw StateError('Auto-stopped ${persisted.id} overlaps ${other.sessionId} (I6).');
      }
    }
  }

  Future<List<OccupiedRange>> _otherRanges(String excludeId) async {
    final List<SessionRow> rows = await (_db.select(
      _db.sessions,
    )..where((row) => row.id.equals(excludeId).not())).get();
    return <OccupiedRange>[
      for (final SessionRow row in rows)
        OccupiedRange(
          sessionId: row.id,
          startedAt: row.startedAt,
          endedAt: row.endedAt,
        ),
    ];
  }

  Future<PlanRow?> _plan(String id) {
    return (_db.select(_db.plans)..where((row) => row.id.equals(id)))
        .getSingleOrNull();
  }

  Future<SubjectRow?> _subject(String id) {
    return (_db.select(_db.subjects)..where((row) => row.id.equals(id)))
        .getSingleOrNull();
  }

  void _assertRecovered(
    Session persisted,
    Session before,
    RecoveryPlanned plan,
  ) {
    if (persisted.status != SessionStatus.completed) {
      throw StateError('Recovered ${persisted.id} is not COMPLETED.');
    }
    if (persisted.endedAt != plan.endedAt) {
      throw StateError('Recovered endedAt differs from the plan.');
    }
    if (persisted.startedAt != before.startedAt) {
      throw StateError('Recovery changed startedAt.');
    }
    if (persisted.segments.length != plan.segments.length) {
      throw StateError('Recovered segment count differs from the plan.');
    }
    if (persisted.segments.first.startAt != before.startedAt ||
        persisted.segments.last.endAt != plan.endedAt) {
      throw StateError('Recovered segment bounds differ from I4.');
    }
    final int duration = persisted.segments.fold<int>(
      0,
      (int sum, Segment segment) =>
          sum + (segment.endAt! - segment.startAt),
    );
    if (duration != plan.durationMs) {
      throw StateError('Recovered duration differs from the plan.');
    }
  }
}