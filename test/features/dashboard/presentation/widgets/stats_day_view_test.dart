import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/stats_breakdown.dart';
import 'package:studymates/features/dashboard/domain/stats_summary.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_day_view.dart';

PlanBreakdown planFixture() {
  return PlanBreakdown(
    row: const BreakdownRow(
      id: 'a',
      name: 'Plan One',
      colorValue: 0xFF5B5BD6,
      duration: Duration(minutes: 90),
      fraction: 1,
      percent: 100,
      isNoSubject: false,
    ),
    subjects: const <BreakdownRow>[
      BreakdownRow(
        id: 'a-math',
        name: 'Math',
        colorValue: 0xFF2BB5A0,
        duration: Duration(minutes: 90),
        fraction: 1,
        percent: 100,
        isNoSubject: false,
      ),
    ],
  );
}

Widget harness({double width = 800}) {
  return MaterialApp(
    theme: lightTheme,
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kScreenPaddingH),
            child: StatsDayView(
              summary: const DaySummary(
                total: Duration(hours: 1, minutes: 30),
                sessionCount: 2,
              ),
              plans: <PlanBreakdown>[planFixture()],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the day summary and breakdown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness());

    // Day summary total and the plan row's duration.
    expect(find.text('1h 30m'), findsNWidgets(2));
    expect(find.text('2 sessions'), findsOneWidget);
    expect(find.text('Breakdown'), findsOneWidget);
    expect(find.text('Plan One'), findsOneWidget);
  });

  testWidgets('the breakdown drills into subjects', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness());

    await tester.tap(find.text('Plan One'));
    await tester.pump();
    expect(find.text('Math'), findsOneWidget);
  });

  testWidgets('lays out without overflow at a narrow width', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(width: 320));

    expect(tester.takeException(), isNull);
    expect(find.text('Plan One'), findsOneWidget);
  });
}
