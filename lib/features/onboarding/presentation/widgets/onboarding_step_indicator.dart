import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';

/// The three-dot onboarding progress indicator.
///
/// [currentStep] is zero-based; the semantics label is one-based
/// ("Step 2 of 3") so screen readers match the copy in the spec.
class OnboardingStepIndicator extends StatelessWidget {
  const OnboardingStepIndicator({
    super.key,
    required this.currentStep,
    this.stepCount = 3,
  });

  /// Zero-based index of the current step.
  final int currentStep;

  /// Number of steps in the flow.
  final int stepCount;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Semantics(
      container: true,
      label: 'Step ${currentStep + 1} of $stepCount',
      child: ExcludeSemantics(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int index = 0; index < stepCount; index++) ...[
              if (index > 0) const SizedBox(width: kOnboardingStepDotGap),
              AnimatedContainer(
                duration: kDurationFast,
                curve: kCurveDefault,
                width: index == currentStep
                    ? kOnboardingStepDotActiveWidth
                    : kOnboardingStepDotSize,
                height: kOnboardingStepDotSize,
                decoration: BoxDecoration(
                  color: index == currentStep
                      ? scheme.primary
                      : scheme.surfaceContainerHighest,
                  borderRadius: const BorderRadius.all(
                    Radius.circular(kOnboardingStepDotSize),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
