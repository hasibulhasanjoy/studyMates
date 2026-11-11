library;

import 'package:intl/intl.dart';

import '../../../core/domain/time/zone_rules.dart';
import 'segment.dart';
import 'session.dart';
import 'validation_error.dart';

/// Pure session validation with an injected `now` (functional spec §15,
/// §7.2 I5, I6; UI spec §6.3).

/// Validates segments and sessions against the §15 rules.
///
/// Every method returns the **first** error found, or `null` when valid.
class SessionValidator {
  const SessionValidator(this.zone);

  /// Zone used to render the `E_OVERLAP` message (`{date}`, `{start}`,
  /// `{end}` on the wall-clock carrier).
  final ZoneRules zone;

  /// Checks `E_END_BEFORE_START`, `E_SEGMENT_ORDER` and `E_FUTURE`.
  ///
  /// With [allowOpenLast] false, any open segment is an error. Empty lists
  /// are not rejected here (`E_NO_TIME` belongs to [validateSession]).
  ValidationError? validateSegments(
    List<Segment> segments,
    int nowMs, {
    bool allowOpenLast = true,
  }) {
    for (int i = 0; i < segments.length; i++) {
      final Segment segment = segments[i];
      if (!segment.isOpen && segment.endAt! <= segment.startAt) {
        return _error(ValidationCode.eEndBeforeStart);
      }
      if (segment.isOpen && (!allowOpenLast || i != segments.length - 1)) {
        return _error(ValidationCode.eSegmentOrder);
      }
      if (i > 0 && segment.startAt < segments[i - 1].effectiveEnd(nowMs)) {
        return _error(ValidationCode.eSegmentOrder);
      }
      if (segment.startAt > nowMs ||
          (!segment.isOpen && segment.endAt! > nowMs)) {
        return _error(ValidationCode.eFuture);
      }
    }
    return null;
  }

  /// Invariant I6: no two sessions overlap.
  ///
  /// - An existing session occupies `[startedAt, endedAt]`; an active one
  ///   (`endedAt == null`) occupies `[startedAt, nowMs]`.
  /// - The candidate occupies
  ///   `[segments.first.startAt, segments.last.endAt ?? nowMs]`.
  /// - Touching endpoints do **not** overlap
  ///   (`a.start < b.end && b.start < a.end`).
  /// - Sessions whose id equals [excludeSessionId] are skipped.
  ///
  /// If several sessions conflict, the earliest by `startedAt` is reported
  /// and set as [ValidationError.conflictingSession].
  ValidationError? validateNoOverlap({
    required List<Segment> segments,
    required List<Session> others,
    required int nowMs,
    String? excludeSessionId,
  }) {
    if (segments.isEmpty) return null;

    final int candidateStart = segments.first.startAt;
    final int candidateEnd = segments.last.endAt ?? nowMs;

    Session? conflict;
    for (final Session other in others) {
      if (excludeSessionId != null && other.id == excludeSessionId) continue;
      final int otherStart = other.startedAt;
      final int otherEnd = other.endedAt ?? nowMs;
      final bool overlaps =
          candidateStart < otherEnd && otherStart < candidateEnd;
      if (overlaps &&
          (conflict == null || other.startedAt < conflict.startedAt)) {
        conflict = other;
      }
    }
    if (conflict == null) return null;

    return ValidationError(
      ValidationCode.eOverlap,
      _overlapMessage(conflict, nowMs),
      conflictingSession: conflict,
    );
  }

  /// Composite used by later tickets (T-20, T-22, T-25), in this fixed order:
  ///
  /// 1. `E_NO_TIME` — empty list or total studied duration is zero.
  /// 2. `E_END_BEFORE_START` — any closed segment with `endAt <= startAt`.
  /// 3. `E_SEGMENT_ORDER` — out-of-order/overlapping segments; an open
  ///    segment that is not last; any open segment when [allowOpenLast] is
  ///    false. Touching segments (`next.start == prev.end`) are allowed.
  /// 4. `E_FUTURE` — any time strictly after [nowMs]; equal to now is fine.
  /// 5. `E_OVERLAP` — candidate range vs other sessions (I6).
  ValidationError? validateSession({
    required List<Segment> segments,
    required List<Session> others,
    required int nowMs,
    String? excludeSessionId,
    bool allowOpenLast = true,
  }) {
    // 1. E_NO_TIME: empty list or zero total duration.
    if (segments.isEmpty) {
      return _error(ValidationCode.eNoTime);
    }
    final int totalMs = segments.fold<int>(0, (int sum, Segment s) {
      final int length = s.effectiveEnd(nowMs) - s.startAt;
      return sum + (length > 0 ? length : 0);
    });
    if (totalMs <= 0) {
      return _error(ValidationCode.eNoTime);
    }

    // 2. E_END_BEFORE_START: any closed segment with endAt <= startAt
    // (checked before E_FUTURE per spec §4.7 step 2).
    for (final Segment segment in segments) {
      if (!segment.isOpen && segment.endAt! <= segment.startAt) {
        return _error(ValidationCode.eEndBeforeStart);
      }
    }

    // 3. E_SEGMENT_ORDER: touching (next.start == prev.end) is allowed.
    for (int i = 0; i < segments.length; i++) {
      final Segment segment = segments[i];
      if (segment.isOpen && (!allowOpenLast || i != segments.length - 1)) {
        return _error(ValidationCode.eSegmentOrder);
      }
      if (i > 0 && segment.startAt < segments[i - 1].effectiveEnd(nowMs)) {
        return _error(ValidationCode.eSegmentOrder);
      }
    }

    // 4. E_FUTURE: strictly after now; equal to now is allowed.
    for (final Segment segment in segments) {
      if (segment.startAt > nowMs ||
          (!segment.isOpen && segment.endAt! > nowMs)) {
        return _error(ValidationCode.eFuture);
      }
    }

    // 5. E_OVERLAP.
    return validateNoOverlap(
      segments: segments,
      others: others,
      nowMs: nowMs,
      excludeSessionId: excludeSessionId,
    );
  }

  /// `E_OVERLAP` message with `{date}` (`EEE d MMM`), `{start}` and `{end}`
  /// (`h:mm a`) filled from the conflicting session's range, rendered in
  /// [zone].
  String _overlapMessage(Session conflicting, int nowMs) {
    final DateTime startWall = zone.toWallClock(conflicting.startedAt);
    final DateTime endWall = zone.toWallClock(conflicting.endedAt ?? nowMs);

    final DateFormat dateFormat = DateFormat('EEE d MMM');
    final DateFormat timeFormat = DateFormat('h:mm a');
    return ValidationCode.eOverlap.template
        .replaceFirst('{date}', dateFormat.format(startWall))
        .replaceFirst('{start}', timeFormat.format(startWall))
        .replaceFirst('{end}', timeFormat.format(endWall));
  }

  /// Names: trim; 1-40 characters after trimming, else `E_NAME_EMPTY`.
  static ValidationError? validateName(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.length > 40) {
      return _error(ValidationCode.eNameEmpty);
    }
    return null;
  }

  static ValidationError _error(ValidationCode code) =>
      ValidationError(code, code.template);
}
