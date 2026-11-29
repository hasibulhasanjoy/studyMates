import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/core/theme/app_theme.dart';
import 'package:studymate/features/onboarding/presentation/widgets/welcome_step.dart';

void main() {
  testWidgets('shows the app name and the promise', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: const Scaffold(body: WelcomeStep()),
      ),
    );

    expect(find.text('StudyMate'), findsOneWidget);
    expect(find.text('Track your study time, calmly.'), findsOneWidget);
    expect(find.byType(Icon), findsOneWidget);
  });
}
