import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/stats_breakdown.dart';
import 'package:studymates/features/dashboard/domain/stats_summary.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_week_view.dart';

PlanBreakdown planFixture() {
  return PlanBreakdown(
    row: const BreakdownRow(
      id: 'a',
      name: 'Plan One',
      colorValue: 0xFF5B5BD6,
      duration: Duration(hours: 2, minutes: 30),
      fraction: 1,
      percent: 100,
      isNoSubject: false,
    ),
    subjects: const <BreakdownRow>[
      BreakdownRow(
        id: 'a-math',
        name: 'Math',
        colorValue: 0xFF2BB5A0,
        duration: Duration(hours: 2, minutes: 30),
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
            child: StatsWeekView(
              summary: const WeekSummary(
                total: Duration(hours: 2, minutes: 30),
                dailyAverage: Duration(hours: 1, minutes: 15),
                bestDay: DateOnly(2026, 11, 5),
                bestDayTotal: Duration(hours: 1, minutes: 30),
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
  testWidgets('shows week summary metrics and the breakdown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Total'), findsOneWidget);
    expect(find.text('Daily average'), findsOneWidget);
    expect(find.text('Best day'), findsOneWidget);
    expect(find.text('1h 15m'), findsOneWidget);
    expect(find.text('Thu 5 Nov'), findsOneWidget);
    expect(find.text('Breakdown'), findsOneWidget);
    expect(find.text('Plan One'), findsOneWidget);
  });

  testWidgets('lays out without overflow at a narrow width', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(width: 320));

    expect(tester.takeException(), isNull);
    expect(find.text('Best day'), findsOneWidget);
  });
}
