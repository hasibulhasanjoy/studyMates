import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/timer/presentation/widgets/focus_ring.dart';

void main() {
  for (final theme in [lightTheme, darkTheme]) {
    testWidgets('renders in ${theme.brightness.name} theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: Center(child: FocusRing(isPaused: false))),
        ),
      );
      expect(find.byType(FocusRing), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('paused ring has lower opacity than running ring', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: FocusRing(isPaused: true))),
      ),
    );
    final pausedColor = tester.widget<DecoratedBox>(find.descendant(
      of: find.byType(FocusRing),
      matching: find.byType(DecoratedBox),
    )).decoration as BoxDecoration;

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: FocusRing(isPaused: false))),
      ),
    );
    final runningColor = tester.widget<DecoratedBox>(find.descendant(
      of: find.byType(FocusRing),
      matching: find.byType(DecoratedBox),
    )).decoration as BoxDecoration;

    expect(pausedColor.border!.top.color.a, lessThan(runningColor.border!.top.color.a));
  });
}
