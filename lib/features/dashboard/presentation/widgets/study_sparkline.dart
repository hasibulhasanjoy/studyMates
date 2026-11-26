import 'package:flutter/material.dart';

import 'package:studymates/core/domain/time/duration_format.dart';
import 'package:studymates/core/theme/tokens.dart';

import '../../domain/plan_sparkline.dart';

/// The small seven-day sparkline on Plan Detail (ticket T-32).
///
/// A plain [CustomPaint] over [points] (oldest first), in the plan's
/// [color], at least [kSparklineMinHeight] tall. No animation and no
/// package: an all-zero series draws a flat baseline. The whole widget
/// exposes one semantics label with the seven-day total.
class StudySparkline extends StatelessWidget {
  /// Creates the sparkline for [points] in [color].
  const StudySparkline({
    super.key,
    required this.points,
    required this.color,
    this.height = kSparklineMinHeight,
  });

  /// Oldest-first study days; two or more points draw a line.
  final List<SparklinePoint> points;

  /// Plan colour used for the line, the current-day dot and the baseline
  /// tint.
  final Color color;

  /// Requested height; never below [kSparklineMinHeight].
  final double height;

  @override
  Widget build(BuildContext context) {
    final int totalMs = sparklineTotalMs(points);
    final String summary =
        'Last 7 days: ${formatDurationShort(Duration(milliseconds: totalMs))}';
    return Semantics(
      label: summary,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height < kSparklineMinHeight ? kSparklineMinHeight : height,
          width: double.infinity,
          child: CustomPaint(
            painter: _SparklinePainter(points: points, color: color),
          ),
        ),
      ),
    );
  }
}

final class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({required this.points, required this.color});

  final List<SparklinePoint> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final double halfStroke = kSparklineStrokeWidth / 2;
    final double bottom = size.height - halfStroke;
    final Paint baseline = Paint()
      ..color = color.withValues(alpha: kSparklineBaselineAlpha / 255)
      ..strokeWidth = kSparklineStrokeWidth;
    canvas.drawLine(Offset(0, bottom), Offset(size.width, bottom), baseline);
    if (points.length < 2) return;

    final int max = sparklineMax(points);
    final double top = halfStroke;
    final double usable = bottom - top < 0 ? 0 : bottom - top;
    final double step = size.width / (points.length - 1);
    final Path path = Path();
    for (int i = 0; i < points.length; i++) {
      final double fraction = max == 0 ? 0 : points[i].durationMs / max;
      final double x = step * i;
      final double y = bottom - usable * fraction;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final Paint line = Paint()
      ..color = color
      ..strokeWidth = kSparklineStrokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, line);

    canvas.drawCircle(
      Offset(size.width, bottom - usable * _lastFraction(max)),
      kSparklineDotRadius,
      Paint()..color = color,
    );
  }

  double _lastFraction(int max) {
    if (max == 0) return 0;
    return points.last.durationMs / max;
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) {
    return oldDelegate.color != color ||
        !_samePoints(oldDelegate.points, points);
  }
}

bool _samePoints(List<SparklinePoint> a, List<SparklinePoint> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
