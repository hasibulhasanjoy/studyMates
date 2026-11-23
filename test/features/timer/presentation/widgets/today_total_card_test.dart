import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/timer/presentation/widgets/stacked_study_bar.dart';
import 'package:studymates/features/timer/presentation/widgets/today_total_card.dart';

void main() {
  group('TodayTotalCard', () {
    testWidgets('shows dash when loading (null total)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(body: TodayTotalCard(totalMs: null, stack: const [])),
        ),
      );

      expect(find.text('\u2013'), findsOneWidget);
      expect(find.byType(StackedStudyBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows formatted total', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: TodayTotalCard(
              totalMs: const Duration(hours: 3, minutes: 20).inMilliseconds,
              stack: const [],
            ),
          ),
        ),
      );

      expect(find.text('3h 20m'), findsOneWidget);
      expect(find.text('studied'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows 0m for zero minutes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(body: TodayTotalCard(totalMs: 0, stack: const [])),
        ),
      );

      expect(find.text('0m'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows 1h 10m for 70 minutes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: TodayTotalCard(
              totalMs: const Duration(hours: 1, minutes: 10).inMilliseconds,
              stack: const [],
            ),
          ),
        ),
      );

      expect(find.text('1h 10m'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders in both light and dark themes', (tester) async {
      for (final theme in [lightTheme, darkTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: TodayTotalCard(totalMs: 3600000, stack: const []),
            ),
          ),
        );

        expect(find.text('1h 0m'), findsOneWidget);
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
            body: TodayTotalCard(totalMs: 3600000, stack: const []),
          ),
        ),
      );

      expect(find.text('1h 0m'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
