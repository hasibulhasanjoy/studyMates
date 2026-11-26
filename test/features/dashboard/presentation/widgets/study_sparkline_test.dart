@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/plan_sparkline.dart';
import 'package:studymates/features/dashboard/presentation/widgets/study_sparkline.dart';

const int minute = 60000;

List<SparklinePoint> points(List<int> minutes) {
  return <SparklinePoint>[
    for (int i = 0; i < minutes.length; i++)
      SparklinePoint(
        studyDay: DateOnly(2026, 11, 3 + i),
        durationMs: minutes[i] * minute,
      ),
  ];
}

Widget wrap(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? lightTheme,
  home: Scaffold(body: Center(child: child)),
);

CustomPainter painterOf(WidgetTester tester) {
  final CustomPaint paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(StudySparkline),
      matching: find.byType(CustomPaint),
    ),
  );
  return paint.painter!;
}

void main() {
  testWidgets('renders at least 40 tall with the seven-day total in its '
      'semantics label', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final List<SparklinePoint> week = points(<int>[0, 30, 0, 0, 0, 0, 60]);

    await tester.pumpWidget(
      wrap(StudySparkline(points: week, color: kSubjectIndigo)),
    );

    expect(tester.getSize(find.byType(StudySparkline)).height, kSparklineMinHeight);
    expect(find.bySemanticsLabel('Last 7 days: 1h 30m'), findsOneWidget);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('a taller height is honoured and a smaller one clamped', (
    tester,
  ) async {
    final List<SparklinePoint> week = points(<int>[10, 0, 20, 0, 0, 0, 5]);

    await tester.pumpWidget(
      wrap(StudySparkline(points: week, color: kSubjectIndigo, height: 72)),
    );
    expect(tester.getSize(find.byType(StudySparkline)).height, 72);

    await tester.pumpWidget(
      wrap(StudySparkline(points: week, color: kSubjectIndigo, height: 10)),
    );
    expect(tester.getSize(find.byType(StudySparkline)).height, kSparklineMinHeight);
  });

  testWidgets('all-zero points draw a flat series without errors', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(StudySparkline(points: points(<int>[0, 0, 0, 0, 0, 0, 0]), color: kSubjectIndigo)),
    );

    expect(tester.takeException(), isNull);
    expect(sparklineMax(points(<int>[0, 0, 0, 0, 0, 0, 0])), 0);
  });

  testWidgets('an empty series does not throw', (tester) async {
    await tester.pumpWidget(
      wrap(
        const StudySparkline(
          points: <SparklinePoint>[],
          color: kSubjectIndigo,
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(StudySparkline)).height, kSparklineMinHeight);
  });

  testWidgets('shouldRepaint only when the points or the colour change', (
    tester,
  ) async {
    final List<SparklinePoint> week = points(<int>[0, 30, 0, 0, 0, 0, 60]);
    await tester.pumpWidget(
      wrap(StudySparkline(points: week, color: kSubjectIndigo)),
    );
    final CustomPainter first = painterOf(tester);

    await tester.pumpWidget(
      wrap(
        StudySparkline(
          points: points(<int>[0, 30, 0, 0, 0, 0, 60]),
          color: kSubjectIndigo,
        ),
      ),
    );
    expect(painterOf(tester).shouldRepaint(first), isFalse);

    await tester.pumpWidget(
      wrap(
        StudySparkline(
          points: points(<int>[0, 30, 0, 0, 0, 0, 61]),
          color: kSubjectIndigo,
        ),
      ),
    );
    expect(painterOf(tester).shouldRepaint(first), isTrue);

    await tester.pumpWidget(
      wrap(StudySparkline(points: week, color: kSubjectTeal)),
    );
    expect(painterOf(tester).shouldRepaint(first), isTrue);
  });

  testWidgets('renders in the dark theme', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudySparkline(points: points(<int>[10, 20, 0, 0, 5, 0, 15]), color: kSubjectAmber),
        theme: darkTheme,
      ),
    );

    expect(tester.takeException(), isNull);
  });
}