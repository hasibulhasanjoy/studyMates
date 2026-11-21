import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/timer_exceptions.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

const int _maxNoteLength = 280;

String _stateOf(Session? s) {
  if (s == null) return 'none';
  switch (s.status) {
    case SessionStatus.running:
      return 'RUNNING';
    case SessionStatus.paused:
      return 'PAUSED';
    case SessionStatus.completed:
      return 'COMPLETED';
  }
}

Never _invalid(Session? s, String action) {
  throw InvalidTransitionException(from: _stateOf(s), action: action);
}

Never _validation(ValidationCode code) {
  throw RepositoryException(code, code.template);
}

void _validateNote(String? note) {
  if (note != null && note.length > _maxNoteLength) {
    throw ArgumentError.value(
      note,
      'note',
      'Note must be at most $_maxNoteLength characters.',
    );
  }
}

Segment _openSegment(String id, int startAt) =>
    Segment(id: id, startAt: startAt, endAt: null);

Session applyStart({
  required String id,
  required String planId,
  String? subjectId,
  required String segmentId,
  required int now,
  Session? active,
}) {
  if (active != null) {
    _validation(ValidationCode.eActiveExists);
  }
  final segment = _openSegment(segmentId, now);
  final session = Session(
    id: id,
    planId: planId,
    subjectId: subjectId,
    startedAt: now,
    endedAt: null,
    status: SessionStatus.running,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: now,
    updatedAt: now,
    segments: <Segment>[segment],
  );
  _assertConsistent(session);
  return session;
}

Session applyPause(Session? s, int now) {
  if (s == null || s.status != SessionStatus.running) {
    _invalid(s, 'pause');
  }
  final open = s.segments.last;
  if (!open.isOpen) {
    throw StateError('RUNNING session must have an open last segment.');
  }
  if (now <= open.startAt) {
    _validation(ValidationCode.eEndBeforeStart);
  }
  final closed = Segment(id: open.id, startAt: open.startAt, endAt: now);
  final segments = <Segment>[...s.segments.take(s.segments.length - 1), closed];
  final next = s.copyWith(
    status: SessionStatus.paused,
    endedAt: null,
    updatedAt: now,
    segments: segments,
  );
  _assertConsistent(next);
  return next;
}

Session applyResume(Session? s, int now, {required String newSegmentId}) {
  if (s == null || s.status != SessionStatus.paused) {
    _invalid(s, 'resume');
  }
  if (s.segments.isEmpty) {
    throw StateError('PAUSED session must have at least one segment.');
  }
  final lastEnd = s.segments.last.endAt;
  if (lastEnd == null) {
    throw StateError('PAUSED session must not have an open segment.');
  }
  if (now < lastEnd) {
    _validation(ValidationCode.eEndBeforeStart);
  }
  final next = s.copyWith(
    status: SessionStatus.running,
    endedAt: null,
    updatedAt: now,
    segments: <Segment>[...s.segments, _openSegment(newSegmentId, now)],
  );
  _assertConsistent(next);
  return next;
}

Session applyStop(
  Session? s, {
  required int stopAt,
  required int now,
  String? note,
}) {
  if (s == null ||
      (s.status != SessionStatus.running && s.status != SessionStatus.paused)) {
    _invalid(s, 'stop');
  }
  _validateNote(note);

  if (s.status == SessionStatus.running) {
    final open = s.segments.last;
    if (!open.isOpen) {
      throw StateError('RUNNING session must have an open last segment.');
    }
    if (stopAt <= open.startAt) {
      _validation(ValidationCode.eEndBeforeStart);
    }
    if (stopAt > now) {
      _validation(ValidationCode.eFuture);
    }
    final closed = Segment(id: open.id, startAt: open.startAt, endAt: stopAt);
    final segments = <Segment>[
      ...s.segments.take(s.segments.length - 1),
      closed,
    ];
    final next = s.copyWith(
      status: SessionStatus.completed,
      endedAt: stopAt,
      updatedAt: now,
      note: note,
      segments: segments,
    );
    _assertConsistent(next);
    return next;
  }

  // PAUSED: stopAt ignored, ended_at is end of last segment.
  if (s.segments.isEmpty) {
    throw StateError('PAUSED session must have at least one segment.');
  }
  final lastEnd = s.segments.last.endAt;
  if (lastEnd == null) {
    throw StateError('PAUSED session must not have an open segment.');
  }
  final next = s.copyWith(
    status: SessionStatus.completed,
    endedAt: lastEnd,
    updatedAt: now,
    note: note,
  );
  _assertConsistent(next);
  return next;
}

void requireDiscardable(Session? s) {
  if (s == null ||
      (s.status != SessionStatus.running && s.status != SessionStatus.paused)) {
    _invalid(s, 'discard');
  }
}

void _assertConsistent(Session s) {
  final segments = s.segments;
  if (segments.isEmpty) {
    throw StateError('Session ${s.id} must have at least one segment.');
  }

  // I2: ordered, non-overlapping, closed segments have start_at < end_at.
  for (var i = 0; i < segments.length; i++) {
    final seg = segments[i];
    if (!seg.isOpen && seg.startAt >= seg.endAt!) {
      throw StateError(
        'Session ${s.id} segment ${seg.id} must have startAt < endAt (I2).',
      );
    }
    if (i > 0) {
      final prev = segments[i - 1];
      final prevEnd = prev.endAt;
      if (prevEnd == null) {
        throw StateError(
          'Session ${s.id} only the last segment may be open (I3/I2).',
        );
      }
      if (seg.startAt < prevEnd) {
        throw StateError(
          'Session ${s.id} segments must be ordered and non-overlapping (I2).',
        );
      }
    }
  }

  final last = segments.last;
  final openCount = segments.where((seg) => seg.isOpen).length;

  switch (s.status) {
    case SessionStatus.running:
      if (openCount != 1 || !last.isOpen) {
        throw StateError(
          'RUNNING session ${s.id} must have exactly one open last segment (I3).',
        );
      }
      if (s.endedAt != null) {
        throw StateError(
          'RUNNING session ${s.id} must have endedAt null (I4).',
        );
      }
      break;
    case SessionStatus.paused:
      if (openCount != 0) {
        throw StateError(
          'PAUSED session ${s.id} must have no open segment (I3).',
        );
      }
      if (s.endedAt != null) {
        throw StateError('PAUSED session ${s.id} must have endedAt null (I4).');
      }
      break;
    case SessionStatus.completed:
      if (openCount != 0) {
        throw StateError(
          'COMPLETED session ${s.id} must have no open segment (I3).',
        );
      }
      if (s.endedAt == null) {
        throw StateError(
          'COMPLETED session ${s.id} must have endedAt set (I4).',
        );
      }
      if (last.endAt != s.endedAt) {
        throw StateError(
          'COMPLETED session ${s.id} endedAt must equal last segment end (I4).',
        );
      }
      break;
  }

  // I4: started_at equals first segment start_at.
  if (segments.first.startAt != s.startedAt) {
    throw StateError(
      'Session ${s.id} startedAt must equal first segment startAt (I4).',
    );
  }
}
