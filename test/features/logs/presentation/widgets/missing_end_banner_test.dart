@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/logs/presentation/widgets/missing_end_banner.dart';

Widget host({
  String message = kRunningMissingEndMessage,
  VoidCallback? onSetEndTime,
  ThemeData? theme,
  double width = 360,
  double textScale = 1,
}) {
  return MaterialApp(
    theme: theme ?? lightTheme,
    builder: (BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: MissingEndBanner(
            message: message,
            onSetEndTime: onSetEndTime,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the running copy with a Set end time action', (
    WidgetTester tester,
  ) async {
    int taps = 0;
    await tester.pumpWidget(host(onSetEndTime: () => taps++));

    expect(find.text(kRunningMissingEndMessage), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text(kSetEndTimeLabel), findsOneWidget);

    await tester.tap(find.text(kSetEndTimeLabel));
    expect(taps, 1);
  });

  testWidgets('shows the paused copy', (WidgetTester tester) async {
    await tester.pumpWidget(
      host(message: kPausedMissingEndMessage, onSetEndTime: () {}),
    );
    expect(find.text(kPausedMissingEndMessage), findsOneWidget);
    expect(find.text(kRunningMissingEndMessage), findsNothing);
  });

  testWidgets('hides the action when no callback is given', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    expect(find.text(kSetEndTimeLabel), findsNothing);
    expect(find.byType(TextButton), findsNothing);
  });

  testWidgets('lays out at 320dp with text scale 1.3', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(width: 320, textScale: 1.3, onSetEndTime: () {}),
    );
    expect(tester.takeException(), isNull);
    expect(find.text(kRunningMissingEndMessage), findsOneWidget);
    final Size button = tester.getSize(find.byType(TextButton));
    expect(button.height, greaterThanOrEqualTo(48));
  });

  testWidgets('renders in the dark theme', (WidgetTester tester) async {
    await tester.pumpWidget(
      host(theme: darkTheme, onSetEndTime: () {}),
    );
    expect(find.text(kRunningMissingEndMessage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
