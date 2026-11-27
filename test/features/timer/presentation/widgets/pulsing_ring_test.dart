@Timeout(Duration(seconds: 30))
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/timer/presentation/widgets/pulsing_ring.dart';

const ValueKey<String> _haloKey = ValueKey<String>('pulsing-ring-halo');
const ValueKey<String> _strokeKey = ValueKey<String>('pulsing-ring-stroke');
const double _size = 200;

Widget _host({required bool isRunning, bool reduceMotion = false}) {
  return MaterialApp(
    theme: lightTheme,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Scaffold(
        body: Center(
          child: PulsingRing(
            isRunning: isRunning,
            size: _size,
            child: const Text('01:24:05'),
          ),
        ),
      ),
    ),
  );
}

double _haloScale(WidgetTester tester) {
  final Transform transform = tester.widget<Transform>(
    find.descendant(of: find.byKey(_haloKey), matching: find.byType(Transform)),
  );
  return transform.transform.getMaxScaleOnAxis();
}

double _haloOpacity(WidgetTester tester) =>
    tester.widget<Opacity>(find.byKey(_haloKey)).opacity;

double _strokeOpacity(WidgetTester tester) =>
    tester.widget<AnimatedOpacity>(find.byKey(_strokeKey)).opacity;

void main() {
  testWidgets('running ring starts at scale 1.0 with the softest halo', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(isRunning: true));

    expect(find.text('01:24:05'), findsOneWidget);
    expect(_haloScale(tester), closeTo(1, 1e-9));
    expect(_haloOpacity(tester), closeTo(kPulseHaloOpacityBegin, 1e-9));
    expect(_strokeOpacity(tester), 1);
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('the halo breathes within the configured bounds', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(isRunning: true));

    await tester.pump(kMotionPulseHalfCycle ~/ 2);
    final double middleScale = _haloScale(tester);
    final double middleOpacity = _haloOpacity(tester);
    expect(middleScale, greaterThan(1));
    expect(middleScale, lessThan(kPulseHaloMaxScale));
    expect(middleOpacity, lessThan(kPulseHaloOpacityBegin));
    expect(middleOpacity, greaterThan(kPulseHaloOpacityEnd));

    await tester.pump(kMotionPulseHalfCycle ~/ 2);
    expect(_haloScale(tester), closeTo(kPulseHaloMaxScale, 1e-6));
    expect(_haloOpacity(tester), closeTo(kPulseHaloOpacityEnd, 1e-6));

    await tester.pump(kMotionPulseHalfCycle);
    expect(_haloScale(tester), closeTo(1, 1e-6));
    expect(_haloOpacity(tester), closeTo(kPulseHaloOpacityBegin, 1e-6));
  });

  testWidgets('paused ring stops the pulse, hides the halo and dims', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(isRunning: false));

    expect(find.text('01:24:05'), findsOneWidget);
    expect(_strokeOpacity(tester), kPulsePausedRingOpacity);
    expect(_haloScale(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pump(const Duration(seconds: 2));
    expect(_strokeOpacity(tester), kPulsePausedRingOpacity);
    expect(_haloScale(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('pausing mid-cycle freezes and fades the halo, not the loop', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(isRunning: true));
    await tester.pump(const Duration(milliseconds: 900));
    final double frozenScale = _haloScale(tester);
    expect(frozenScale, greaterThan(1));

    await tester.pumpWidget(_host(isRunning: false));
    await tester.pump(kMotionMedium);
    await tester.pump();

    expect(_strokeOpacity(tester), kPulsePausedRingOpacity);
    expect(_haloScale(tester), closeTo(frozenScale, 1e-9));
    for (int i = 0; i < 5 && tester.hasRunningAnimations; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pump(const Duration(seconds: 2));
    expect(_haloScale(tester), closeTo(frozenScale, 1e-9));
  });

  testWidgets('resuming restarts the pulse from where it stopped', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(isRunning: false));
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(_host(isRunning: true));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pump(const Duration(milliseconds: 750));
    expect(_haloScale(tester), greaterThan(1));
    expect(_strokeOpacity(tester), 1);
  });

  testWidgets('reduced motion keeps the running ring static', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(isRunning: true, reduceMotion: true));

    expect(tester.hasRunningAnimations, isFalse);
    expect(_haloScale(tester), 1);
    expect(_haloOpacity(tester), closeTo(kPulseHaloOpacityBegin, 1e-9));
    expect(_strokeOpacity(tester), 1);

    await tester.pump(const Duration(seconds: 2));
    expect(_haloScale(tester), 1);
  });

  testWidgets('the ring stays inside its size and keeps the child visible', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(isRunning: true));
    await tester.pump(const Duration(milliseconds: 750));

    expect(
      tester.getSize(find.byType(PulsingRing)),
      const Size(_size, _size),
    );
    expect(find.text('01:24:05'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The halo may paint outside the box; it must never affect layout.
    final Rect ringRect = tester.getRect(find.byType(PulsingRing));
    expect(ringRect.width, _size);
    expect(math.max(ringRect.width, ringRect.height), _size);
  });
}
