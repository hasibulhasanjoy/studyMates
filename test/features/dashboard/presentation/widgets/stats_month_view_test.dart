import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/stats_breakdown.dart';
import 'package:studymates/features/dashboard/domain/stats_summary.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_month_view.dart';

PlanBreakdown planFixture() {
  return PlanBreakdown(
    row: const BreakdownRow(
      id: 'a',
      name: 'Plan One',
      colorValue: 0xFF5B5BD6,
      duration: Duration(hours: 12, minutes: 30),
      fraction: 1,
      percent: 100,
      isNoSubject: false,
    ),
    subjects: const <BreakdownRow>[
      BreakdownRow(
        id: 'a-math',
        name: 'Math',
        colorValue: 0xFF2BB5A0,
        duration: Duration(hours: 12, minutes: 30),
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
            child: StatsMonthView(
              summary: const MonthSummary(
                total: Duration(hours: 12, minutes: 30),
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
  testWidgets('shows the month total and the breakdown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness());

    expect(find.text('Total'), findsOneWidget);
    // Month summary total and the plan row's duration.

    expect(find.text('12h 30m'), findsNWidgets(2));
    expect(find.text('Breakdown'), findsOneWidget);
    expect(find.text('Plan One'), findsOneWidget);
  });

  testWidgets('lays out without overflow at a narrow width', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(width: 320));

    expect(tester.takeException(), isNull);
    expect(find.text('Plan One'), findsOneWidget);
  });
}
