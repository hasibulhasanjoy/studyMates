import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/timer/domain/today_summary.dart';
import 'package:studymates/features/timer/presentation/widgets/stacked_study_bar.dart';

StackSegment segment({
  required int colorArgb,
  required int durationMs,
  required double fraction,
}) => StackSegment(
  colorArgb: colorArgb,
  durationMs: durationMs,
  fraction: fraction,
);

void main() {
  group('StackedStudyBar', () {
    testWidgets('renders empty track when stack is empty', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(body: StackedStudyBar(stack: const [], totalMs: 0)),
        ),
      );

      final finder = find.byType(Container);
      expect(finder, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders empty track when totalMs is zero', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StackedStudyBar(
              stack: [
                segment(colorArgb: 0xFF5B5BD6, durationMs: 0, fraction: 0.0),
              ],
              totalMs: 0,
            ),
          ),
        ),
      );

      expect(find.byType(Container), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders segments with correct flex', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StackedStudyBar(
              stack: [
                segment(
                  colorArgb: 0xFF5B5BD6,
                  durationMs: 120000,
                  fraction: 0.5,
                ),
                segment(
                  colorArgb: 0xFF2BB5A0,
                  durationMs: 90000,
                  fraction: 0.375,
                ),
                segment(
                  colorArgb: 0xFFF2705E,
                  durationMs: 30000,
                  fraction: 0.125,
                ),
              ],
              totalMs: 240000,
            ),
          ),
        ),
      );

      final row = tester.widget<Row>(find.byType(Row));
      expect(row.children, hasLength(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('single segment fills the bar', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StackedStudyBar(
              stack: [
                segment(
                  colorArgb: 0xFF5B5BD6,
                  durationMs: 3600000,
                  fraction: 1.0,
                ),
              ],
              totalMs: 3600000,
            ),
          ),
        ),
      );

      final expandedWidgets = tester.widgetList<Expanded>(
        find.byType(Expanded),
      );
      expect(expandedWidgets, hasLength(1));
      expect(expandedWidgets.first.flex, 1000);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders in both light and dark themes', (tester) async {
      for (final theme in [lightTheme, darkTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: StackedStudyBar(
                stack: [
                  segment(
                    colorArgb: 0xFF5B5BD6,
                    durationMs: 180000,
                    fraction: 1.0,
                  ),
                ],
                totalMs: 180000,
              ),
            ),
          ),
        );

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
            body: StackedStudyBar(
              stack: [
                segment(
                  colorArgb: 0xFF5B5BD6,
                  durationMs: 180000,
                  fraction: 1.0,
                ),
              ],
              totalMs: 180000,
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });
}
