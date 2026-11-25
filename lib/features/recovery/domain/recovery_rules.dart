import 'package:studymates/core/time/minute_precision.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

/// Pure recovery rules for finishing a forgotten session (functional spec
/// §8.5, ticket T-25).
///
/// The rules never touch the database: they take the stored status, the
/// session's segments, the chosen end time, the injected `now` and the ranges
/// occupied by other sessions, and return either a [RecoveryPlanned] segment
/// list or a [RecoveryRejected] validation failure. The repository applies the
/// plan inside one transaction and repeats the checks there.
///
/// Check order (first failure wins): `E_SESSION_NOT_ACTIVE`, `E_FUTURE`,
/// `E_END_BEFORE_START`, `E_NO_TIME`, `E_OVERLAP`.
final class RecoveryRules {
  const RecoveryRules._();

  /// Computes the recovered segment list for an active session that ends at
  /// [endAt].
  ///
  /// [status] must be RUNNING or PAUSED; a COMPLETED session is rejected with
  /// `E_SESSION_NOT_ACTIVE`. [startedAt] is the stored session start and must
  /// equal the first segment's start (I4). [others] are the ranges occupied by
  /// every other session, excluding this one.
  static RecoveryResult plan({
    required SessionStatus status,
    required List<Segment> segments,
    required int startedAt,
    required int endAt,
    required int now,
    required List<OccupiedRange> others,
  }) {
    if (status == SessionStatus.completed) {
      return const RecoveryRejected(ValidationCode.eSessionNotActive);
    }
    if (endAt > now) {
      return const RecoveryRejected(ValidationCode.eFuture);
    }
    if (endAt <= startedAt) {
      return const RecoveryRejected(ValidationCode.eEndBeforeStart);
    }
    if (segments.isEmpty) {
      return const RecoveryRejected(ValidationCode.eNoTime);
    }

    final List<Segment> ordered = List<Segment>.of(segments)
      ..sort((Segment a, Segment b) => a.startAt.compareTo(b.startAt));

    final List<Segment> planned = switch (status) {
      SessionStatus.running => _runningSegments(ordered, endAt),
      SessionStatus.paused => _pausedSegments(ordered, endAt),
      SessionStatus.completed => const <Segment>[],
    };

    final List<Segment> closed = <Segment>[];
    int durationMs = 0;
    for (final Segment segment in planned) {
      final int? segmentEnd = segment.endAt;
      if (segmentEnd == null) {
        throw StateError('Recovery planned an open segment: $segment');
      }
      final int length = segmentEnd - segment.startAt;
      if (length <= 0) continue;
      closed.add(segment);
      durationMs += length;
    }
    if (closed.isEmpty) {
      return const RecoveryRejected(ValidationCode.eNoTime);
    }

    final int endedAt = closed.last.endAt!;
    final OccupiedRange? conflict = _overlap(
      startedAt: startedAt,
      endedAt: endedAt,
      others: others,
      now: now,
    );
    if (conflict != null) {
      return RecoveryRejected(ValidationCode.eOverlap, conflict: conflict);
    }

    final Map<String, Segment> originalById = <String, Segment>{
      for (final Segment segment in segments) segment.id: segment,
    };
    final Set<String> keptIds = <String>{
      for (final Segment segment in closed) segment.id,
    };
    final List<Segment> changed = <Segment>[];
    for (final Segment segment in closed) {
      if (originalById[segment.id] != segment) changed.add(segment);
    }
    final List<Segment> dropped = <Segment>[
      for (final Segment segment in ordered)
        if (!keptIds.contains(segment.id)) segment,
    ];

    return RecoveryPlanned(
      segments: closed,
      changedSegments: changed,
      droppedSegments: dropped,
      endedAt: endedAt,
      durationMs: durationMs,
    );
  }

  /// The end time the screen starts with.
  ///
  /// PAUSED uses the exact stored pause timestamp (the last segment's end),
  /// never a minute-floored value: the one-tap Finish must keep the pause
  /// time. RUNNING uses [now] floored to the minute, because a forgotten
  /// running session has no stored end.
  static int defaultEndAt({
    required SessionStatus status,
    required List<Segment> segments,
    required int now,
  }) {
    if (status == SessionStatus.paused && segments.isNotEmpty) {
      final int? pauseAt = segments.last.endAt;
      if (pauseAt != null) return pauseAt;
    }
    return floorToMinuteMs(now);
  }

  /// RUNNING: close the open last segment when [endAt] is after its start;
  /// otherwise drop it and trim the earlier closed segments to [endAt].
  static List<Segment> _runningSegments(List<Segment> segments, int endAt) {
    final Segment open = segments.last;
    if (!open.isOpen) {
      throw StateError('RUNNING session has no open last segment: $open');
    }
    if (endAt > open.startAt) {
      return <Segment>[
        ...segments.take(segments.length - 1),
        open.copyWith(endAt: endAt),
      ];
    }
    return _trimClosed(segments.take(segments.length - 1).toList(), endAt);
  }

  /// PAUSED: extend the last segment when [endAt] is later than the pause,
  /// otherwise trim the segment list to [endAt].
  static List<Segment> _pausedSegments(List<Segment> segments, int endAt) {
    final Segment last = segments.last;
    final int? pauseAt = last.endAt;
    if (pauseAt == null) {
      throw StateError('PAUSED session has an open last segment: $last');
    }
    if (endAt == pauseAt) return List<Segment>.of(segments);
    if (endAt > pauseAt) {
      return <Segment>[
        ...segments.take(segments.length - 1),
        last.copyWith(endAt: endAt),
      ];
    }
    return _trimClosed(segments, endAt);
  }

  /// Drops every segment that starts at or after [endAt] and shortens the one
  /// segment that spans [endAt]. Earlier segments are untouched.
  static List<Segment> _trimClosed(List<Segment> segments, int endAt) {
    final List<Segment> result = <Segment>[];
    for (final Segment segment in segments) {
      if (segment.startAt >= endAt) break;
      final int? segmentEnd = segment.endAt;
      if (segmentEnd == null) {
        throw StateError('Closed segment is open: $segment');
      }
      result.add(
        segmentEnd > endAt ? segment.copyWith(endAt: endAt) : segment,
      );
    }
    return result;
  }

  /// The earliest other session that overlaps `[startedAt, endedAt]`, or null.
  static OccupiedRange? _overlap({
    required int startedAt,
    required int endedAt,
    required List<OccupiedRange> others,
    required int now,
  }) {
    OccupiedRange? earliest;
    for (final OccupiedRange other in others) {
      final int otherEnd = other.endedAt ?? now;
      if (startedAt < otherEnd && other.startedAt < endedAt) {
        if (earliest == null ||
            other.startedAt < earliest.startedAt ||
            (other.startedAt == earliest.startedAt &&
                other.sessionId.compareTo(earliest.sessionId) < 0)) {
          earliest = other;
        }
      }
    }
    return earliest;
  }
}

/// Result of [RecoveryRules.plan].
sealed class RecoveryResult {
  const RecoveryResult();
}

/// A legal recovery: the final closed segments plus the rows that change.
final class RecoveryPlanned extends RecoveryResult {
  /// Creates a plan; every list is copied into an unmodifiable list.
  RecoveryPlanned({
    required List<Segment> segments,
    required List<Segment> changedSegments,
    required List<Segment> droppedSegments,
    required this.endedAt,
    required this.durationMs,
  }) : segments = List<Segment>.unmodifiable(segments),
       changedSegments = List<Segment>.unmodifiable(changedSegments),
       droppedSegments = List<Segment>.unmodifiable(droppedSegments);

  /// The final chronological, all-closed segment list.
  final List<Segment> segments;

  /// Planned segments whose stored row must be updated (only `endAt` moves).
  final List<Segment> changedSegments;

  /// Stored segments to delete.
  final List<Segment> droppedSegments;

  /// New session end: the last remaining segment's end (I4).
  final int endedAt;

  /// Sum of the final segments' lengths (I5).
  final int durationMs;

  @override
  bool operator ==(Object other) =>
      other is RecoveryPlanned &&
      other.endedAt == endedAt &&
      other.durationMs == durationMs &&
      _listEquals(other.segments, segments) &&
      _listEquals(other.changedSegments, changedSegments) &&
      _listEquals(other.droppedSegments, droppedSegments);

  @override
  int get hashCode {
    int hash = Object.hash(endedAt, durationMs);
    for (final Segment segment in segments) {
      hash = Object.hash(hash, segment);
    }
    for (final Segment segment in changedSegments) {
      hash = Object.hash(hash, segment);
    }
    for (final Segment segment in droppedSegments) {
      hash = Object.hash(hash, segment);
    }
    return hash;
  }

  @override
  String toString() =>
      'RecoveryPlanned($startedAt -> $endedAt, ${durationMs}ms, '
      '${segments.length} segments, ${droppedSegments.length} dropped)';

  /// First segment start; unchanged by recovery.
  int get startedAt => segments.first.startAt;
}

/// A rejected recovery: the first failure in the fixed check order.
final class RecoveryRejected extends RecoveryResult {
  /// Creates a rejection. [conflict] is set only for `E_OVERLAP`.
  const RecoveryRejected(this.code, {this.conflict});

  /// The failing validation code.
  final ValidationCode code;

  /// The earliest conflicting session range, only for `E_OVERLAP`.
  final OccupiedRange? conflict;

  @override
  bool operator ==(Object other) =>
      other is RecoveryRejected &&
      code == other.code &&
      conflict == other.conflict;

  @override
  int get hashCode => Object.hash(code, conflict);

  @override
  String toString() =>
      'RecoveryRejected(${code.code}${conflict == null ? '' : ', $conflict'})';
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}