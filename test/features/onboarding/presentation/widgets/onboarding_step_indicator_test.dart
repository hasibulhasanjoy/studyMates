import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/onboarding/presentation/widgets/onboarding_step_indicator.dart';

void main() {
  testWidgets('has the one-based semantics label for every step', (
    WidgetTester tester,
  ) async {
    for (int step = 0; step < 3; step++) {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(body: OnboardingStepIndicator(currentStep: step)),
        ),
      );

      expect(find.bySemanticsLabel('Step ${step + 1} of 3'), findsOneWidget);
    }
  });
}
