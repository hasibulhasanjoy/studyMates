import 'package:flutter/material.dart';

import '../../../../core/motion/reduce_motion.dart';
import '../../../../core/theme/tokens.dart';
import 'focus_ring.dart';

/// The Focus Screen timer ring with a soft breathing halo (FR-FOC-2, A-1..A-4).
///
/// The stroke itself is the existing [FocusRing]; while the session runs a
/// second, translucent ring behind it scales from 1.0 to [kPulseHaloMaxScale]
/// and fades from [kPulseHaloOpacityBegin] to [kPulseHaloOpacityEnd] in a
/// 1500 ms half cycle, reversing back. Pausing stops the loop, fades the halo
/// out and dims the stroke to [kPulsePausedRingOpacity]. Reduced motion keeps
/// the ring static.
class PulsingRing extends StatefulWidget {
  /// Creates a ring of [size] logical pixels around [child].
  const PulsingRing({
    super.key,
    required this.isRunning,
    required this.size,
    required this.child,
  });

  /// Whether the timer is running; false when paused.
  final bool isRunning;

  /// Diameter of the ring in logical pixels.
  final double size;

  /// Content centred inside the ring (timer digits, paused label).
  final Widget child;

  @override
  State<PulsingRing> createState() => _PulsingRingState();
}

class _PulsingRingState extends State<PulsingRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _halo;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: kMotionPulseHalfCycle,
    );
    _halo = CurvedAnimation(
      parent: _controller,
      curve: kMotionCurvePulse,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = shouldReduceMotion(context);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(PulsingRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isRunning != widget.isRunning) _syncAnimation();
  }

  void _syncAnimation() {
    final bool shouldRun = widget.isRunning && !_reducedMotion;
    if (shouldRun) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _halo.dispose();
    _controller.dispose();
    super.dispose();
  }

  Widget _buildHalo(BuildContext context) {
    return AnimatedBuilder(
      animation: _halo,
      builder: (BuildContext context, Widget? child) {
        final double progress = _halo.value;
        final double scale =
            1 + (kPulseHaloMaxScale - 1) * progress;
        final double opacity =
            kPulseHaloOpacityBegin +
            (kPulseHaloOpacityEnd - kPulseHaloOpacityBegin) * progress;
        return Opacity(
          key: const ValueKey<String>('pulsing-ring-halo'),
          opacity: opacity,
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).colorScheme.primary,
            width: kPulseHaloWidth,
          ),
        ),
        child: SizedBox(width: widget.size, height: widget.size),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Duration fade = motionDuration(context, kMotionMedium);
    final bool showHalo = widget.isRunning && !_reducedMotion;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: <Widget>[
            ExcludeSemantics(
              child: AnimatedOpacity(
                opacity: showHalo ? 1 : 0,
                duration: fade,
                curve: kMotionCurveTransition,
                child: _buildHalo(context),
              ),
            ),
            ExcludeSemantics(
              child: AnimatedOpacity(
                key: const ValueKey<String>('pulsing-ring-stroke'),
                opacity: widget.isRunning ? 1 : kPulsePausedRingOpacity,
                duration: fade,
                curve: kMotionCurveTransition,
                child: SizedBox(
                  width: widget.size,
                  height: widget.size,
                  child: const FocusRing(isPaused: false),
                ),
              ),
            ),
            widget.child,
          ],
        ),
      ),
    );
  }
}
