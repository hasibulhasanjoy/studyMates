/// One timed run inside a [Session] (functional spec §7.1, §7.2 I2).
///
/// A pause is the gap between two segments; paused time is never stored as
/// such. `endAt == null` marks the single open segment of a running session.
final class Segment {
  const Segment({
    required this.id,
    required this.startAt,
    required this.endAt,
  });

  final String id;

  /// UTC epoch milliseconds.
  final int startAt;

  /// UTC epoch milliseconds, or null while the segment is open.
  final int? endAt;

  /// True while the session is running (the one open segment).
  bool get isOpen => endAt == null;

  /// [endAt] if closed, else [nowMs] — for duration math (I5).
  int effectiveEnd(int nowMs) => endAt ?? nowMs;

  Segment copyWith({String? id, int? startAt, Object? endAt = _unset}) {
    return Segment(
      id: id ?? this.id,
      startAt: startAt ?? this.startAt,
      endAt: identical(endAt, _unset) ? this.endAt : endAt as int?,
    );
  }

  static const Object _unset = Object();

  @override
  bool operator ==(Object other) =>
      other is Segment &&
      id == other.id &&
      startAt == other.startAt &&
      endAt == other.endAt;

  @override
  int get hashCode => Object.hash(id, startAt, endAt);

  @override
  String toString() =>
      'Segment($id, $startAt -> ${endAt ?? 'open'})';
}
