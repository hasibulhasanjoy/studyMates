import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/timer/presentation/widgets/active_session_card.dart';

void main() {
  group('ActiveSessionCard', () {
    testWidgets('shows running state', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: ActiveSessionCard(
              isRunning: true,
              elapsed: const Duration(hours: 1, minutes: 10, seconds: 30),
              onOpen: () {},
            ),
          ),
        ),
      );

      expect(find.text('Session running'), findsOneWidget);
      expect(find.text('01:10:30'), findsOneWidget);
      expect(find.byKey(const Key('active_session_open')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows paused state', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: ActiveSessionCard(
              isRunning: false,
              elapsed: const Duration(minutes: 5),
              onOpen: () {},
            ),
          ),
        ),
      );

      expect(find.text('Session paused'), findsOneWidget);
      expect(find.text('00:05:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Open callback is invoked', (tester) async {
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: ActiveSessionCard(
              isRunning: true,
              elapsed: const Duration(hours: 2),
              onOpen: () => opened = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('active_session_open')));
      expect(opened, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders in both light and dark themes', (tester) async {
      for (final theme in [lightTheme, darkTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: ActiveSessionCard(
                isRunning: true,
                elapsed: const Duration(hours: 1),
                onOpen: () {},
              ),
            ),
          ),
        );

        expect(find.text('Session running'), findsOneWidget);
        expect(find.text('01:00:00'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('renders at text scale 1.3 without overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            body: ActiveSessionCard(
              isRunning: true,
              elapsed: const Duration(hours: 1),
              onOpen: () {},
            ),
          ),
        ),
      );

      expect(find.text('Session running'), findsOneWidget);
      expect(find.text('01:00:00'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
