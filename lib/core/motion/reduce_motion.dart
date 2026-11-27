import 'package:flutter/widgets.dart';

/// Whether the platform asks the app to reduce motion (accessibility A-4).
///
/// When this is true, decorative loops stop and one-shot transitions finish
/// immediately; nothing becomes unusable.
bool shouldReduceMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

/// [duration], or [Duration.zero] when the platform asks for reduced motion.
Duration motionDuration(BuildContext context, Duration duration) =>
    shouldReduceMotion(context) ? Duration.zero : duration;
