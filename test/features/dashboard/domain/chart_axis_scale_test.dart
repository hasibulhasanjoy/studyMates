@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/dashboard/domain/chart_axis_scale.dart';

void main() {
  group('ChartAxisScale.forMaxMinutes', () {
    test('uses the documented zero fallback', () {
      const ChartAxisScale expected = ChartAxisScale(
        maxY: 60,
        interval: 30,
      );
      expect(ChartAxisScale.forMaxMinutes(0), expected);
      expect(ChartAxisScale.forMaxMinutes(-12), expected);
      expect(ChartAxisScale.forMaxMinutes(double.nan), expected);
      expect(ChartAxisScale.forMaxMinutes(double.infinity), expected);
    });

    test('rounds up and picks the first interval within five bands', () {
      expect(
        ChartAxisScale.forMaxMinutes(10),
        const ChartAxisScale(maxY: 15, interval: 15),
      );
      expect(
        ChartAxisScale.forMaxMinutes(100),
        const ChartAxisScale(maxY: 120, interval: 30),
      );
      expect(
        ChartAxisScale.forMaxMinutes(600),
        const ChartAxisScale(maxY: 720, interval: 180),
      );
      expect(
        ChartAxisScale.forMaxMinutes(1200),
        const ChartAxisScale(maxY: 1440, interval: 360),
      );
    });

    test('an exact hour still gets headroom for a rounded bar top', () {
      // 60 minutes: 60/15 -> 4 full bands, plus one -> 75, which fits.
      expect(
        ChartAxisScale.forMaxMinutes(60),
        const ChartAxisScale(maxY: 75, interval: 15),
      );
    });

    test('every value up to 25 hours has headroom and at most five bands', () {
      final Set<double> allowedIntervals = <double>{
        15,
        30,
        60,
        120,
        180,
        240,
        360,
        480,
        720,
      };

      for (double minutes = 0; minutes <= 1500; minutes += 7) {
        final ChartAxisScale scale = ChartAxisScale.forMaxMinutes(minutes);
        expect(
          scale.maxY,
          greaterThan(minutes),
          reason: 'top must leave headroom for $minutes minutes',
        );
        expect(
          scale.maxY / scale.interval,
          lessThanOrEqualTo(5),
          reason: 'too many bands for $minutes minutes',
        );
        expect(scale.maxY % scale.interval, 0);
        expect(allowedIntervals, contains(scale.interval));
      }
    });
  });

  group('formatAxisMinutes', () {
    test('formats zero, minutes and whole hours', () {
      expect(formatAxisMinutes(0), '0');
      expect(formatAxisMinutes(-5), '0');
      expect(formatAxisMinutes(0.9), '0');
      expect(formatAxisMinutes(45), '45m');
      expect(formatAxisMinutes(59.9), '59m');
      expect(formatAxisMinutes(60), '1h');
      expect(formatAxisMinutes(60.1), '1h');
      expect(formatAxisMinutes(120), '2h');
      expect(formatAxisMinutes(180), '3h');
    });

    test('formats mixed hours and minutes', () {
      expect(formatAxisMinutes(75), '1h 15m');
      expect(formatAxisMinutes(90), '1h 30m');
      expect(formatAxisMinutes(119.9), '1h 59m');
      expect(formatAxisMinutes(1500), '25h');
    });
  });
}
