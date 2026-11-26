import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/domain/time/duration_format.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/theme/tokens.dart';
import '../../../logs/presentation/log_formatters.dart';
import '../../domain/day_detail.dart';

/// Horizontal stacked bar of one study day's subject segments, with a legend.
///
/// Purely presentational: segments arrive ranked by time and already carry
/// their resolved colour (decision D7). The bar is only shown when there is
/// time to draw, so a zero-duration day leaves no empty rail behind (D13).
class DaySubjectBar extends StatelessWidget {
  /// Creates the bar for [segments] out of [total] studied time.
  const DaySubjectBar({
    super.key,
    required this.segments,
    required this.total,
  });

  /// Ranked subject segments (all positive durations).
  final List<DayBarSegment> segments;

  /// The day's total studied time.
  final Duration total;

  String _labelFor(DayBarSegment segment, Map<String, int> labelCounts) {
    if ((labelCounts[segment.label] ?? 0) <= 1) return segment.label;
    return '${segment.planName} $kLogBreadcrumbSeparator ${segment.label}';
  }

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty || total <= Duration.zero) {
      return const SizedBox.shrink();
    }

    final ThemeData theme = Theme.of(context);
    final Map<String, int> labelCounts = <String, int>{};
    for (final DayBarSegment segment in segments) {
      labelCounts[segment.label] = (labelCounts[segment.label] ?? 0) + 1;
    }
    final List<String> labels = <String>[
      for (final DayBarSegment segment in segments)
        _labelFor(segment, labelCounts),
    ];
    final String semanticsLabel =
        'Subject breakdown: '
        '${<String>[
          for (int i = 0; i < segments.length; i++)
            '${labels[i]} ${formatDurationShort(segments[i].total)}',
        ].join(', ')}';

    return Semantics(
      container: true,
      label: semanticsLabel,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(kDayBarRadius),
            child: SizedBox(
              height: kDayBarHeight,
              child: Row(
                children: <Widget>[
                  for (int i = 0; i < segments.length; i++)
                    Expanded(
                      flex: math.max(
                        kDayBarMinFlex,
                        segments[i].total.inSeconds,
                      ),
                      child: Tooltip(
                        message:
                            '${labels[i]} $kLogDetailSeparator '
                            '${formatDurationShort(segments[i].total)}',
                        child: ColoredBox(
                          key: ValueKey<String>(
                            'day-bar-segment-'
                            '${segments[i].planId}-'
                            '${segments[i].subjectId ?? 'none'}',
                          ),
                          color: Color(segments[i].colorArgb),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: kDayBarToLegendGap),
          Wrap(
            spacing: kDayLegendGap,
            runSpacing: kDayLegendRunGap,
            children: <Widget>[
              for (int i = 0; i < segments.length; i++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: kDayLegendDotSize,
                      height: kDayLegendDotSize,
                      decoration: BoxDecoration(
                        color: Color(segments[i].colorArgb),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: kSpace4),
                    Flexible(
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.label.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: kSpace4),
                    Text(
                      formatDurationShort(segments[i].total),
                      style: AppTextStyles.label.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
