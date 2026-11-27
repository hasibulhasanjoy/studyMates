@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/logs/presentation/widgets/log_empty_state.dart';

Widget host(
  Widget child, {
  ThemeData? theme,
  double width = 360,
  double textScale = 1,
}) {
  return MaterialApp(
    theme: theme ?? lightTheme,
    builder: (BuildContext context, Widget? inner) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner!,
    ),
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  );
}

void main() {
  group('LogEmptyState', () {
    testWidgets('explains the empty list and offers to add a session', (
      tester,
    ) async {
      await tester.pumpWidget(host(LogEmptyState(onAdd: () {})));

      expect(find.text(EmptyStateCopy.logEmpty), findsOneWidget);
      expect(find.text(EmptyStateCopy.addSession), findsOneWidget);
      expect(find.byIcon(Icons.history_edu_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the button calls onAdd', (tester) async {
      int taps = 0;
      await tester.pumpWidget(host(LogEmptyState(onAdd: () => taps += 1)));

      await tester.tap(find.text(EmptyStateCopy.addSession));
      await tester.pump();

      expect(taps, 1);
    });

    testWidgets('renders in both themes', (tester) async {
      for (final ThemeData theme in <ThemeData>[lightTheme, darkTheme]) {
        await tester.pumpWidget(
          host(LogEmptyState(onAdd: () {}), theme: theme),
        );

        expect(find.text(EmptyStateCopy.logEmpty), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('fits a narrow screen at 1.3 scale', (tester) async {
      await tester.pumpWidget(
        host(LogEmptyState(onAdd: () {}), width: 280, textScale: 1.3),
      );

      expect(find.text(EmptyStateCopy.addSession), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
