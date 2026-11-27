@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/motion/reduce_motion.dart';

void main() {
  testWidgets('shouldReduceMotion follows MediaQuery.disableAnimations', (
    WidgetTester tester,
  ) async {
    late bool reduced;
    late Duration kept;
    late Duration dropped;

    Future<void> pump({required bool disableAnimations}) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: disableAnimations),
          child: Builder(
            builder: (BuildContext context) {
              reduced = shouldReduceMotion(context);
              kept = motionDuration(context, kProbeDuration);
              dropped = motionDuration(context, kProbeDuration);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
    }

    await pump(disableAnimations: false);
    expect(reduced, isFalse);
    expect(kept, kProbeDuration);

    await pump(disableAnimations: true);
    expect(reduced, isTrue);
    expect(dropped, Duration.zero);
  });
}

const Duration kProbeDuration = Duration(milliseconds: 300);
