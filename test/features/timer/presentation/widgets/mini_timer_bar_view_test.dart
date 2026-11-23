import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/timer/presentation/widgets/mini_timer_bar_view.dart';

void main() {
  group('MiniTimerBarView', () {
    testWidgets('renders label and HH:MM:SS elapsed time', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: MiniTimerBarView(
              label: 'BCS › English',
              elapsed: const Duration(hours: 1, minutes: 24, seconds: 5),
              isPaused: false,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('BCS › English'), findsOneWidget);
      expect(find.text('01:24:05'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('running shows Studying and the running icon', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: MiniTimerBarView(
              label: 'BCS › English',
              elapsed: const Duration(minutes: 5),
              isPaused: false,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('Studying'), findsOneWidget);
      expect(find.byIcon(Symbols.play_arrow), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('paused shows Paused and the paused icon dimmed', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: MiniTimerBarView(
              label: 'BCS › English',
              elapsed: const Duration(minutes: 5),
              isPaused: true,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('Paused'), findsOneWidget);
      expect(find.byIcon(Symbols.pause), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('time text uses tabular figures', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: MiniTimerBarView(
              label: 'BCS › English',
              elapsed: const Duration(minutes: 5),
              isPaused: false,
              onTap: () {},
            ),
          ),
        ),
      );

      final timeFinder = find.text('00:05:00');
      expect(timeFinder, findsOneWidget);
      final style = tester.widget<Text>(timeFinder).style;
      expect(
        style?.fontFeatures,
        contains(FontFeature.tabularFigures()),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('tap calls onTap exactly once', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: MiniTimerBarView(
              label: 'BCS › English',
              elapsed: const Duration(minutes: 5),
              isPaused: false,
              onTap: () => taps++,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(MiniTimerBarView));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('height is at least 64', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: MiniTimerBarView(
              label: 'BCS › English',
              elapsed: const Duration(minutes: 5),
              isPaused: false,
              onTap: () {},
            ),
          ),
        ),
      );

      final size = tester.getSize(find.byType(MiniTimerBarView));
      expect(size.height, greaterThanOrEqualTo(64));
      expect(tester.takeException(), isNull);
    });

    testWidgets('long label is ellipsized without overflow', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            body: MiniTimerBarView(
              label:
                  'This is a very long plan name › অ longer বাংলা subject name that should never overflow',
              elapsed: const Duration(minutes: 5),
              isPaused: false,
              onTap: () {},
            ),
          ),
        ),
      );

      final longLabel = 'This is a very long plan name › অ longer বাংলা subject name that should never overflow';
      final textFinder = find.text(longLabel);
      expect(textFinder, findsOneWidget);
      expect(
        tester.widget<Text>(textFinder).overflow,
        TextOverflow.ellipsis,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders in light and dark themes', (tester) async {
      for (final theme in [lightTheme, darkTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: MiniTimerBarView(
                label: 'BCS › English',
                elapsed: const Duration(hours: 1),
                isPaused: false,
                onTap: () {},
              ),
            ),
          ),
        );

        expect(find.text('BCS › English'), findsOneWidget);
        expect(find.text('01:00:00'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('semantics is a button with the expected label', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: MiniTimerBarView(
              label: 'BCS › English',
              elapsed: const Duration(minutes: 5),
              isPaused: false,
              onTap: () {},
            ),
          ),
        ),
      );

      expect(
        find.bySemanticsLabel('Studying BCS › English. Open timer.'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('00:05:00'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
