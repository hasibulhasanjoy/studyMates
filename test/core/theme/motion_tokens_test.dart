@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/tokens.dart';

void main() {
  test('transition durations stay inside the 200-300 ms ease-out rule', () {
    expect(kMotionShort.inMilliseconds, inInclusiveRange(200, 300));
    expect(kMotionMedium.inMilliseconds, inInclusiveRange(200, 300));
    expect(kMotionLong.inMilliseconds, inInclusiveRange(200, 300));
    expect(kMotionCurveTransition, Curves.easeOut);
  });

  test('count-up and pulse use their own longer durations and curves', () {
    expect(kMotionCountUp, const Duration(milliseconds: 600));
    expect(kMotionPulseHalfCycle, const Duration(milliseconds: 1500));
    expect(kMotionCurvePulse, Curves.easeInOut);
  });

  test('pulse bounds are calm and the paused ring is dimmed', () {
    expect(kPulseHaloMaxScale, greaterThan(1));
    expect(kPulseHaloMaxScale, lessThanOrEqualTo(1.1));
    expect(kPulseHaloOpacityBegin, inInclusiveRange(0, 1));
    expect(kPulseHaloOpacityEnd, inInclusiveRange(0, 1));
    expect(kPulseHaloOpacityBegin, greaterThan(kPulseHaloOpacityEnd));
    expect(kPulsePausedRingOpacity, inExclusiveRange(0, 1));
  });

  test('timeline tokens match the UI spec values', () {
    expect(kTimelineBlockHeight, 28);
    expect(kTimelineMinBlockWidth, 3);
    expect(kTimelineBlockRadius, 6);
    expect(kTimelineBlockOutlineWidth, 1);
    expect(kTimelineLabelCount, 4);
    expect(kTimelineTrackHeight, lessThan(kTimelineBlockHeight));
    expect(kTimelineMarkerSize, greaterThan(0));
  });
}
