import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/domain/time/zone_rules.dart';
import '../../../../core/motion/reduce_motion.dart';
import '../../../../core/theme/tokens.dart';
import '../../domain/day_timeline_layout.dart';

const String kTimelineContinuesText = 'continues past day end';

const ValueKey<String> _continuesMarkerKey = ValueKey<String>(
  'timeline-continues-marker',
);

final DateFormat _hourFormat = DateFormat.j();
final DateFormat _hourMinuteFormat = DateFormat.jm();

/// The read-only Day timeline (FR-DSH-14, A-7..A-11).
///
/// Draws one block per completed segment on the study-day axis, a thin
/// surface-variant track, hour labels at 0/25/50/75 percent, and a chevron
/// plus caption when a block runs past the day end. The widget is purely
/// presentational: [timeline] is built by [DayTimelineLayout] and colours
/// come from [blockColors] keyed by segment id.
class DayTimelineView extends StatelessWidget {
  /// Creates the timeline.
  const DayTimelineView({
    super.key,
    required this.timeline,
    required this.blockColors,
    required this.zone,
  });

  /// Positioned blocks and label instants.
  final DayTimeline timeline;

  /// Fill colour for each block, keyed by segment id.
  final Map<String, Color> blockColors;

  /// Zone used to turn label and summary instants into wall-clock text.
  final ZoneRules zone;

  @override
  Widget build(BuildContext context) {
    if (timeline.isEmpty) return const SizedBox.shrink();
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextScaler textScaler = MediaQuery.textScalerOf(context);
    final Duration growDuration = motionDuration(context, kMotionLong);
    final TextStyle? labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return Semantics(
      container: true,
      label: _semanticsLabel(),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            if (!width.isFinite || width <= 0) {
              return const SizedBox.shrink();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  height: kTimelineBlockHeight,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Positioned(
                        left: 0,
                        right: 0,
                        top: kTimelineTrackTop,
                        height: kTimelineTrackHeight,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(
                              kTimelineTrackHeight,
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: 1),
                          duration: growDuration,
                          curve: kMotionCurveTransition,
                          builder:
                              (
                                BuildContext context,
                                double value,
                                Widget? child,
                              ) => Transform.scale(
                                scaleX: value,
                                alignment: Alignment.centerLeft,
                                child: child,
                              ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: _blocks(width, scheme),
                          ),
                        ),
                      ),
                      if (timeline.continuesPastDayEnd)
                        Positioned(
                          right: 0,
                          top: (kTimelineBlockHeight - kTimelineMarkerSize) / 2,
                          child: Container(
                            key: _continuesMarkerKey,
                            width: kTimelineMarkerSize,
                            height: kTimelineMarkerSize,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: scheme.surface,
                            ),
                            child: Icon(
                              Icons.chevron_right,
                              size: kTimelineMarkerSize,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: kTimelineLabelGap),
                SizedBox(
                  width: width,
                  height: textScaler.scale(kTimelineLabelHeight),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: _labels(width, labelStyle),
                  ),
                ),
                if (timeline.continuesPastDayEnd) ...<Widget>[
                  const SizedBox(height: kTimelineCaptionTopGap),
                  Text(
                    kTimelineContinuesText,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _blocks(double width, ColorScheme scheme) {
    return <Widget>[
      for (final TimelineBlock block in timeline.blocks)
        _positionedBlock(block, width, scheme),
    ];
  }

  Widget _positionedBlock(
    TimelineBlock block,
    double width,
    ColorScheme scheme,
  ) {
    final double rawWidth = (block.endFraction - block.startFraction) * width;
    final double drawnWidth = math.max(rawWidth, kTimelineMinBlockWidth);
    final double lastLeft = math.max(0, width - drawnWidth);
    final double left = math.min(block.startFraction * width, lastLeft);
    final Radius radius = Radius.circular(
      math.min(kTimelineBlockRadius, drawnWidth / 2),
    );
    return Positioned(
      left: left,
      top: 0,
      width: drawnWidth,
      height: kTimelineBlockHeight,
      child: DecoratedBox(
        key: ValueKey<String>('timeline-block-${block.segmentId}'),
        decoration: BoxDecoration(
          color: blockColors[block.segmentId] ?? scheme.primary,
          borderRadius: BorderRadius.horizontal(
            left: radius,
            right: block.clippedAtEnd ? Radius.zero : radius,
          ),
          border: Border.all(
            color: scheme.surface,
            width: kTimelineBlockOutlineWidth,
          ),
        ),
      ),
    );
  }

  List<Widget> _labels(double width, TextStyle? style) {
    return <Widget>[
      for (int i = 0; i < timeline.labelInstantsMs.length; i++)
        Positioned(
          left: DayTimeline.labelFractions[i] * width,
          top: 0,
          child: FractionalTranslation(
            translation: i == 0 ? Offset.zero : const Offset(-0.5, 0),
            child: Text(
              _formatLabel(timeline.labelInstantsMs[i]),
              style: style,
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ),
    ];
  }

  String _formatLabel(int instantMs) {
    final DateTime wall = zone.toWallClock(instantMs);
    return wall.minute == 0
        ? _hourFormat.format(wall)
        : _hourMinuteFormat.format(wall);
  }

  String _semanticsLabel() {
    final int count = timeline.blocks.length;
    final String noun = count == 1 ? 'study block' : 'study blocks';
    final String from = _formatLabel(timeline.blocks.first.startMs);
    final String to = _formatLabel(timeline.blocks.last.endMs);
    return 'Timeline of the day: $count $noun from $from to $to';
  }
}
