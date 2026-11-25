import 'package:drift/drift.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart' as db;
import 'package:studymates/features/timer/domain/segment.dart' as domain;
import 'package:studymates/features/timer/domain/session.dart' as domain;

domain.SessionStatus _domainStatus(db.SessionStatus status) {
  return switch (status) {
    db.SessionStatus.running => domain.SessionStatus.running,
    db.SessionStatus.paused => domain.SessionStatus.paused,
    db.SessionStatus.completed => domain.SessionStatus.completed,
  };
}

db.SessionStatus _dbStatus(domain.SessionStatus status) {
  return switch (status) {
    domain.SessionStatus.running => db.SessionStatus.running,
    domain.SessionStatus.paused => db.SessionStatus.paused,
    domain.SessionStatus.completed => db.SessionStatus.completed,
  };
}

/// Converts one stored session source to its domain value.
domain.SessionSource sessionSourceFromRow(db.SessionSource source) {
  return switch (source) {
    db.SessionSource.timer => domain.SessionSource.timer,
    db.SessionSource.manual => domain.SessionSource.manual,
  };
}

/// Converts one stored segment row to a domain [domain.Segment].
///
/// The caller is responsible for ordering rows by `start_at` when order
/// matters; this keeps a corrupt row readable instead of throwing.
domain.Segment segmentFromRow(SegmentRow row) =>
    domain.Segment(id: row.id, startAt: row.startAt, endAt: row.endAt);

db.SessionSource _dbSource(domain.SessionSource source) {
  return switch (source) {
    domain.SessionSource.timer => db.SessionSource.timer,
    domain.SessionSource.manual => db.SessionSource.manual,
  };
}

/// Converts Drift rows to a domain [Session].
///
/// [segmentRows] are sorted by `start_at`. Throws [StateError] if the stored
/// status/segments/ended_at combination is inconsistent (I2, I3, I4).
domain.Session sessionFromRows(SessionRow row, List<SegmentRow> segmentRows) {
  final sorted = List<SegmentRow>.of(segmentRows)
    ..sort((a, b) => a.startAt.compareTo(b.startAt));
  final segments = sorted.map(segmentFromRow).toList(growable: false);

  final session = domain.Session(
    id: row.id,
    planId: row.planId,
    subjectId: row.subjectId,
    startedAt: row.startedAt,
    endedAt: row.endedAt,
    status: _domainStatus(row.status),
    source: sessionSourceFromRow(row.source),
    note: row.note,
    needsReview: row.needsReview,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    segments: segments,
  );
  _assertLoadedConsistent(session);
  return session;
}

void _assertLoadedConsistent(domain.Session session) {
  final segments = session.segments;
  if (segments.isEmpty) {
    throw StateError(
      'Session ${session.id} has no segments but status ${session.status.name}.',
    );
  }

  for (var i = 0; i < segments.length; i++) {
    final seg = segments[i];
    if (!seg.isOpen && seg.startAt >= seg.endAt!) {
      throw StateError(
        'Session ${session.id} segment ${seg.id} has startAt >= endAt.',
      );
    }
    if (i > 0) {
      final prev = segments[i - 1];
      if (prev.endAt == null) {
        throw StateError(
          'Session ${session.id} has an open segment that is not last.',
        );
      }
      if (seg.startAt < prev.endAt!) {
        throw StateError(
          'Session ${session.id} segments overlap or are out of order.',
        );
      }
    }
  }

  final openCount = segments.where((s) => s.isOpen).length;
  final last = segments.last;
  switch (session.status) {
    case domain.SessionStatus.running:
      if (openCount != 1 || !last.isOpen || session.endedAt != null) {
        throw StateError(
          'Session ${session.id} status RUNNING disagrees with segments/endedAt.',
        );
      }
      break;
    case domain.SessionStatus.paused:
      if (openCount != 0 || session.endedAt != null) {
        throw StateError(
          'Session ${session.id} status PAUSED disagrees with segments/endedAt.',
        );
      }
      break;
    case domain.SessionStatus.completed:
      if (openCount != 0 ||
          session.endedAt == null ||
          last.endAt != session.endedAt) {
        throw StateError(
          'Session ${session.id} status COMPLETED disagrees with segments/endedAt.',
        );
      }
      break;
  }

  if (segments.first.startAt != session.startedAt) {
    throw StateError(
      'Session ${session.id} startedAt does not match first segment startAt.',
    );
  }
}

/// Companion for persisting a full session row.
SessionsCompanion sessionToCompanion(domain.Session session) {
  return SessionsCompanion.insert(
    id: session.id,
    planId: session.planId,
    subjectId: Value(session.subjectId),
    startedAt: session.startedAt,
    endedAt: Value(session.endedAt),
    status: _dbStatus(session.status),
    source: _dbSource(session.source),
    note: Value(session.note),
    needsReview: Value(session.needsReview),
    createdAt: session.createdAt,
    updatedAt: session.updatedAt,
  );
}

/// Companion for persisting a segment row.
SessionSegmentsCompanion segmentToCompanion(
  domain.Segment segment,
  String sessionId, {
  required int nowMs,
}) {
  return SessionSegmentsCompanion.insert(
    id: segment.id,
    sessionId: sessionId,
    startAt: segment.startAt,
    endAt: Value(segment.endAt),
    createdAt: nowMs,
    updatedAt: nowMs,
  );
}

/// Groups joined (session, segment?) rows into domain sessions.
///
/// Segments are ordered by `start_at` within each session. Sessions are ordered
/// by `started_at` ascending.
List<domain.Session> groupJoinRows(
  Iterable<({SessionRow session, SegmentRow? segment})> rows,
) {
  final byId = <String, ({SessionRow session, List<SegmentRow> segments})>{};
  for (final row in rows) {
    final entry = byId.putIfAbsent(
      row.session.id,
      () => (session: row.session, segments: <SegmentRow>[]),
    );
    final seg = row.segment;
    if (seg != null) {
      entry.segments.add(seg);
    }
  }
  final sessions = byId.values.map((e) {
    final segs = List<SegmentRow>.of(e.segments)
      ..sort((a, b) => a.startAt.compareTo(b.startAt));
    return sessionFromRows(e.session, segs);
  }).toList();
  sessions.sort((a, b) => a.startedAt.compareTo(b.startedAt));
  return sessions;
}
