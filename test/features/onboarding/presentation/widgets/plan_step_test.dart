@Timeout(Duration(seconds: 20))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/onboarding/presentation/widgets/plan_step.dart';

Future<void> pumpPlanStep(
  WidgetTester tester, {
  String planName = '',
  String subjectName = '',
  String? planNameError,
  String? subjectNameError,
  ValueChanged<String>? onPlanNameChanged,
  ValueChanged<String>? onSubjectNameChanged,
  ValueChanged<int>? onColorChanged,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: PlanStep(
              planName: planName,
              planColorArgb: 0xFF5B5BD6,
              subjectName: subjectName,
              planNameError: planNameError,
              subjectNameError: subjectNameError,
              onPlanNameChanged: onPlanNameChanged ?? (_) {},
              onSubjectNameChanged: onSubjectNameChanged ?? (_) {},
              onColorChanged: onColorChanged ?? (_) {},
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the title and body copy', (WidgetTester tester) async {
    await pumpPlanStep(tester);

    expect(find.text('What are you studying?'), findsOneWidget);
    expect(
      find.text(
        'Create a plan (like Final exam) and its first subject (like Math). '
        'You can add more later in Library.',
      ),
      findsOneWidget,
    );
    expect(find.text('Plan name'), findsOneWidget);
    expect(find.text('First subject (optional)'), findsOneWidget);
  });

  testWidgets('shows the plan error text when given one', (
    WidgetTester tester,
  ) async {
    await pumpPlanStep(tester, planNameError: 'This name already exists.');

    expect(find.text('This name already exists.'), findsOneWidget);
  });

  testWidgets('subject is disabled until the plan name is non-empty', (
    WidgetTester tester,
  ) async {
    await pumpPlanStep(tester);

    TextField subjectField() => tester.widget<TextField>(
      find.byKey(const Key('onboarding_subject_name')),
    );

    expect(subjectField().enabled, isFalse);

    await tester.enterText(
      find.byKey(const Key('onboarding_plan_name')),
      'BCS',
    );
    await tester.pump();

    expect(subjectField().enabled, isTrue);

    await tester.enterText(find.byKey(const Key('onboarding_plan_name')), '');
    await tester.pump();

    expect(subjectField().enabled, isFalse);
  });

  testWidgets('forwards plan and subject edits', (WidgetTester tester) async {
    final List<String> planNames = <String>[];
    final List<String> subjectNames = <String>[];
    await pumpPlanStep(
      tester,
      onPlanNameChanged: planNames.add,
      onSubjectNameChanged: subjectNames.add,
    );

    await tester.enterText(
      find.byKey(const Key('onboarding_plan_name')),
      'BCS',
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('onboarding_subject_name')),
      'English',
    );
    await tester.pump();

    expect(planNames, contains('BCS'));
    expect(subjectNames, contains('English'));
  });

  testWidgets('tapping a swatch fires the color callback', (
    WidgetTester tester,
  ) async {
    final List<int> colors = <int>[];
    await pumpPlanStep(tester, onColorChanged: colors.add);

    final Finder teal = find.byKey(const Key('color_swatch_Teal'));
    await tester.ensureVisible(teal);
    await tester.pump();
    await tester.tap(teal);
    await tester.pump();

    expect(colors, <int>[0xFF2BB5A0]);
  });

  testWidgets('renders at text scale 1.3 without overflow', (
    WidgetTester tester,
  ) async {
    await pumpPlanStep(tester, planName: 'BCS', textScale: 1.3);

    expect(tester.takeException(), isNull);
  });
}
