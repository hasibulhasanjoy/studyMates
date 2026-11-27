import '../../timer/domain/segment.dart';

/// Where the hour labels sit along the Day timeline axis (A-8).
const List<double> kDayTimelineLabelFractions = <double>[0, 0.25, 0.5, 0.75];

/// One study block on the Day timeline, positioned as a fraction of the
/// study-day axis.
final class TimelineBlock {
  /// Creates a block for [segmentId] of [sessionId].
  const TimelineBlock({
    required this.sessionId,
    required this.segmentId,
    required this.startMs,
    required this.endMs,
    required this.startFraction,
    required this.endFraction,
    required this.clippedAtEnd,
  });

  /// Session that owns the segment.
  final String sessionId;

  /// Segment id, also used as the widget key.
  final String segmentId;

  /// Start instant after clipping to the study day.
  final int startMs;

  /// End instant after clipping to the study day.
  final int endMs;

  /// Start position in `[0, 1]` along the study day.
  final double startFraction;

  /// End position in `[0, 1]` along the study day.
  final double endFraction;

  /// True when the real end lies after the study day and was clipped.
  final bool clippedAtEnd;

  /// Width of the block as a fraction of the axis.
  double get widthFraction => endFraction - startFraction;

  @override
  bool operator ==(Object other) =>
      other is TimelineBlock &&
      sessionId == other.sessionId &&
      segmentId == other.segmentId &&
      startMs == other.startMs &&
      endMs == other.endMs &&
      startFraction == other.startFraction &&
      endFraction == other.endFraction &&
      clippedAtEnd == other.clippedAtEnd;

  @override
  int get hashCode => Object.hash(
    sessionId,
    segmentId,
    startMs,
    endMs,
    startFraction,
    endFraction,
    clippedAtEnd,
  );

  @override
  String toString() =>
      'TimelineBlock($sessionId/$segmentId, $startMs-$endMs, '
      '${startFraction.toStringAsFixed(4)}-${endFraction.toStringAsFixed(4)})';
}

/// The positioned blocks and label instants for one study day.
final class DayTimeline {
  /// Creates a timeline; [blocks] must already be sorted.
  DayTimeline({
    required List<TimelineBlock> blocks,
    required this.continuesPastDayEnd,
    required List<int> labelInstantsMs,
  }) : blocks = List<TimelineBlock>.unmodifiable(blocks),
       labelInstantsMs = List<int>.unmodifiable(labelInstantsMs);

  /// Blocks in chronological order.
  final List<TimelineBlock> blocks;

  /// True when at least one block was clipped at the day end.
  final bool continuesPastDayEnd;

  /// Instants behind the four hour labels.
  final List<int> labelInstantsMs;

  /// Fraction positions of the hour labels.
  static const List<double> labelFractions = kDayTimelineLabelFractions;

  /// True when the day has no drawable block.
  bool get isEmpty => blocks.isEmpty;

  /// True when the day has at least one drawable block.
  bool get isNotEmpty => blocks.isNotEmpty;
}

/// Turns session segments into positioned blocks on the study-day axis
/// (FR-DSH-14, A-7..A-11).
///
/// The axis is `[rangeStartMs, rangeEndMs)`; a segment is positioned by its
/// real millisecond offsets. Completed segments only: an open segment (a
/// running session) is skipped, and a segment that lies entirely outside the
/// range is dropped. A segment that crosses the day end is clipped at
/// [rangeEndMs] and flagged [TimelineBlock.clippedAtEnd].
abstract final class DayTimelineLayout {
  /// Builds the timeline for [sessions], keyed by session id.
  static DayTimeline build({
    required Map<String, List<Segment>> sessions,
    required int rangeStartMs,
    required int rangeEndMs,
  }) {
    final int length = rangeEndMs - rangeStartMs;
    if (length <= 0) {
      throw ArgumentError.value(
        length,
        'rangeEndMs - rangeStartMs',
        'The study-day range must be positive',
      );
    }

    final List<TimelineBlock> blocks = <TimelineBlock>[];
    for (final MapEntry<String, List<Segment>> entry in sessions.entries) {
      for (final Segment segment in entry.value) {
        final int? end = segment.endAt;
        if (end == null) continue;
        final int start = segment.startAt;
        final int clippedStart = start < rangeStartMs ? rangeStartMs : start;
        final int clippedEnd = end > rangeEndMs ? rangeEndMs : end;
        if (clippedEnd <= clippedStart) continue;
        blocks.add(
          TimelineBlock(
            sessionId: entry.key,
            segmentId: segment.id,
            startMs: clippedStart,
            endMs: clippedEnd,
            startFraction: (clippedStart - rangeStartMs) / length,
            endFraction: (clippedEnd - rangeStartMs) / length,
            clippedAtEnd: end > rangeEndMs,
          ),
        );
      }
    }

    blocks.sort((TimelineBlock a, TimelineBlock b) {
      final int byStart = a.startMs.compareTo(b.startMs);
      if (byStart != 0) return byStart;
      final int byEnd = a.endMs.compareTo(b.endMs);
      if (byEnd != 0) return byEnd;
      final int bySession = a.sessionId.compareTo(b.sessionId);
      if (bySession != 0) return bySession;
      return a.segmentId.compareTo(b.segmentId);
    });

    return DayTimeline(
      blocks: blocks,
      continuesPastDayEnd: blocks.any((TimelineBlock b) => b.clippedAtEnd),
      labelInstantsMs: <int>[
        for (final double fraction in kDayTimelineLabelFractions)
          rangeStartMs + (length * fraction).round(),
      ],
    );
  }
}
