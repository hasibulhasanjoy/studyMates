// Pure axis-scale math for the T-29 week chart.
//
// Kept outside `presentation/` so the tick choice and label rules are unit
// testable without a widget tree.

/// The candidate Y-axis intervals, in minutes, from finest to coarsest.
const List<int> _kChartAxisIntervals = <int>[
  15,
  30,
  60,
  120,
  180,
  240,
  360,
  480,
  720,
];

/// A rounded Y-axis range for the week bar chart.
///
/// The chart picks the smallest interval whose rounded top produces at most
/// five grid bands. That keeps the grid readable and guarantees there is
/// headroom above the tallest bar, so its rounded top is never clipped at
/// the plot edge.
final class ChartAxisScale {
  /// Creates a scale with an explicit top and interval (minutes).
  const ChartAxisScale({required this.maxY, required this.interval});

  /// A scale that comfortably contains [maxMinutes] of study time.
  factory ChartAxisScale.forMaxMinutes(double maxMinutes) {
    if (!maxMinutes.isFinite || maxMinutes <= 0) {
      return const ChartAxisScale(maxY: 60, interval: 30);
    }

    for (final int interval in _kChartAxisIntervals) {
      final double maxY = _roundedTop(maxMinutes, interval);
      if (maxY / interval <= 5) {
        return ChartAxisScale(maxY: maxY, interval: interval.toDouble());
      }
    }

    const int interval = 720;
    return ChartAxisScale(
      maxY: _roundedTop(maxMinutes, interval),
      interval: interval.toDouble(),
    );
  }

  /// Top of the Y axis, in minutes; always greater than the input maximum.
  final double maxY;

  /// Distance between horizontal grid lines, in minutes.
  final double interval;

  /// The first interval multiple strictly above [minutes].
  static double _roundedTop(double minutes, int interval) {
    return ((minutes / interval).floor() + 1) * interval.toDouble();
  }

  @override
  bool operator ==(Object other) =>
      other is ChartAxisScale &&
      maxY == other.maxY &&
      interval == other.interval;

  @override
  int get hashCode => Object.hash(maxY, interval);

  @override
  String toString() => 'ChartAxisScale(maxY: $maxY, interval: $interval)';
}

/// Compact Y-axis label for [minutes].
///
/// Whole hours read `2h`; whole minutes under an hour read `45m`; mixed
/// values read `1h 30m`. Negative and fractional inputs are floored to a
/// non-negative whole minute, matching the chart's integer-minute axis.
String formatAxisMinutes(double minutes) {
  final int total = minutes.isFinite ? minutes.floor() : 0;
  if (total <= 0) return '0';
  if (total < 60) return '${total}m';

  final int hours = total ~/ 60;
  final int rest = total % 60;
  if (rest == 0) return '${hours}h';
  return '${hours}h ${rest}m';
}
