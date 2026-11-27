import 'package:flutter/material.dart';

import '../domain/time/duration_format.dart';
import '../motion/reduce_motion.dart';
import '../theme/tokens.dart';

/// A duration label that counts up to [durationMs] (A-5, A-6).
///
/// The first build animates from `0m`; a later value change starts from the
/// currently displayed number. The animation only ever changes the displayed
/// digits, so the layout stays stable (tabular figures), and assistive
/// technology always reads the final value through [Semantics].
class AnimatedDurationText extends StatelessWidget {
  /// Creates a count-up label for [durationMs].
  const AnimatedDurationText({
    super.key,
    required this.durationMs,
    required this.style,
    this.prefix = '',
    this.suffix = '',
  });

  /// Final duration in milliseconds; negatives are treated as zero.
  final int durationMs;

  /// Base text style; tabular figures are added.
  final TextStyle style;

  /// Text shown before the number (for example a currency symbol).
  final String prefix;

  /// Text shown after the number.
  final String suffix;

  String _label(int milliseconds) =>
      '$prefix${formatDurationShort(Duration(milliseconds: milliseconds))}'
      '$suffix';

  @override
  Widget build(BuildContext context) {
    final int target = durationMs < 0 ? 0 : durationMs;
    final TextStyle resolvedStyle = style.copyWith(
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    final String finalLabel = _label(target);

    final Widget text;
    if (shouldReduceMotion(context)) {
      text = Text(finalLabel, style: resolvedStyle);
    } else {
      text = TweenAnimationBuilder<int>(
        tween: IntTween(begin: 0, end: target),
        duration: kMotionCountUp,
        curve: kMotionCurveTransition,
        builder: (BuildContext context, int value, Widget? child) =>
            Text(_label(value), style: resolvedStyle),
      );
    }

    return Semantics(
      label: finalLabel,
      excludeSemantics: true,
      child: text,
    );
  }
}
