@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/text_styles.dart';
import 'package:studymates/core/widgets/animated_duration_text.dart';

Widget _app({
  required int durationMs,
  bool reduceMotion = false,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    theme: lightTheme,
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduceMotion,
        textScaler: textScaler,
      ),
      child: Scaffold(
        body: Center(
          child: AnimatedDurationText(
            durationMs: durationMs,
            style: AppTextStyles.display,
          ),
        ),
      ),
    ),
  );
}

void main() {
  const int twoHours = 2 * Duration.millisecondsPerHour;

  testWidgets('counts up from 0m to the final value', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(durationMs: twoHours));

    expect(find.text('0m'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('2h 0m'), findsNothing);
    expect(find.text('0m'), findsNothing);
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('2h 0m'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a new value counts from the currently displayed one', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(durationMs: twoHours));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('2h 0m'), findsOneWidget);

    await tester.pumpWidget(_app(durationMs: Duration.millisecondsPerHour));
    expect(find.text('2h 0m'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('1h 0m'), findsNothing);
    expect(find.text('0m'), findsNothing);

    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('1h 0m'), findsOneWidget);
  });

  testWidgets('reduced motion shows the final value immediately', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(durationMs: twoHours, reduceMotion: true));

    expect(find.text('2h 0m'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pump(const Duration(milliseconds: 10));
    expect(find.text('2h 0m'), findsOneWidget);
  });

  testWidgets('semantics announce the final value during the count-up', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();

    await tester.pumpWidget(_app(durationMs: twoHours));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('2h 0m'), findsNothing);
    expect(
      tester.getSemantics(find.byType(AnimatedDurationText)).label,
      '2h 0m',
    );
    handle.dispose();
  });

  testWidgets('uses tabular figures on the animated digits', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(durationMs: twoHours));
    await tester.pump(const Duration(milliseconds: 700));

    final Text text = tester.widget<Text>(find.text('2h 0m'));

    expect(text.style?.fontFeatures, const <FontFeature>[
      FontFeature.tabularFigures(),
    ]);
  });

  testWidgets('renders a zero duration as 0m', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_app(durationMs: 0));
    expect(find.text('0m'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('0m'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
