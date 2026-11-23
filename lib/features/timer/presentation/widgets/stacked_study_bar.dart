import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';
import '../../domain/today_summary.dart';

/// A thin stacked bar showing how today's study time splits by (plan, subject).
///
/// Each segment's width is proportional to its duration share of [totalMs].
/// Segments with zero width are clamped to at least 1 unit of flex so they
/// remain visible. When [stack] is empty, only the track is shown.
class StackedStudyBar extends StatelessWidget {
  const StackedStudyBar({
    super.key,
    required this.stack,
    required this.totalMs,
  });

  final List<StackSegment> stack;
  final int totalMs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trackColor = theme.colorScheme.surfaceContainerHighest;

    if (stack.isEmpty || totalMs == 0) {
      return Container(
        height: kSpace8,
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: BorderRadius.circular(kSpace4),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(kSpace4),
      child: Row(
        children: stack.map((segment) {
          final flex = (segment.fraction * 1000).round().clamp(1, 1000);
          return Expanded(
            flex: flex,
            child: Container(height: kSpace8, color: Color(segment.colorArgb)),
          );
        }).toList(),
      ),
    );
  }
}
