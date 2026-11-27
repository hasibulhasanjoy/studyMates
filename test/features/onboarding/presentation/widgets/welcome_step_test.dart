import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/onboarding/presentation/widgets/welcome_step.dart';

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

    expect(find.text('StudyMates'), findsOneWidget);
    expect(find.text('Track your study time, calmly.'), findsOneWidget);
    expect(find.byType(Icon), findsOneWidget);
  });
}
