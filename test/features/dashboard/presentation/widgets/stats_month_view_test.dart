import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/month_heatmap_data.dart';
import 'package:studymates/features/dashboard/domain/stats_breakdown.dart';
import 'package:studymates/features/dashboard/domain/stats_summary.dart';
import 'package:studymates/features/dashboard/presentation/widgets/month_heatmap.dart';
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

MonthHeatmapData monthData({
  required int month,
  required DateTime today,
  Map<DateTime, int> totals = const <DateTime, int>{},
}) {
  return buildMonthHeatmap(
    month: DateTime(2026, month, 1),
    dayTotalsMs: totals,
    today: today,
  );
}

Widget harness({
  double width = 800,
  MonthHeatmapData? heatmap,
  ValueChanged<DateTime>? onDayTap,
  List<PlanBreakdown>? plans,
}) {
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
              plans: plans ?? <PlanBreakdown>[planFixture()],
              heatmap: heatmap,
              onDayTap: onDayTap,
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
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Total'), findsOneWidget);
    expect(find.text('12h 30m'), findsNWidgets(2));
    expect(find.text('Breakdown'), findsOneWidget);
    expect(find.text('Plan One'), findsOneWidget);
    expect(find.byType(MonthHeatmap), findsNothing);
  });

  testWidgets('heatmap sits between the total and the breakdown and taps', (
    WidgetTester tester,
  ) async {
    final List<DateTime> tapped = <DateTime>[];
    final MonthHeatmapData heatmap = monthData(
      month: 11,
      today: DateTime(2026, 11, 12),
      totals: <DateTime, int>{
        DateTime(2026, 11, 10): const Duration(minutes: 90).inMilliseconds,
      },
    );
    await tester.pumpWidget(
      harness(heatmap: heatmap, onDayTap: (DateTime date) => tapped.add(date)),
    );

    expect(find.byType(MonthHeatmap), findsOneWidget);
    final double summaryY = tester.getTopLeft(find.text('Total')).dy;
    final double heatmapY = tester.getTopLeft(find.byType(MonthHeatmap)).dy;
    final double breakdownY = tester.getTopLeft(find.text('Breakdown')).dy;
    expect(summaryY, lessThan(heatmapY));
    expect(heatmapY, lessThan(breakdownY));

    await tester.tap(
      find.byKey(const ValueKey<String>('heatmap-day-2026-11-10')),
    );
    await tester.pump();
    expect(tapped, <DateTime>[DateTime(2026, 11, 10)]);
  });

  testWidgets('empty month still shows the grid and hides the breakdown', (
    WidgetTester tester,
  ) async {
    final MonthHeatmapData heatmap = monthData(
      month: 11,
      today: DateTime(2026, 11, 12),
    );
    await tester.pumpWidget(
      harness(
        heatmap: heatmap,
        onDayTap: (DateTime date) {},
        plans: const <PlanBreakdown>[],
      ),
    );

    expect(find.byType(MonthHeatmap), findsOneWidget);
    expect(find.text(kMonthHeatmapEmptyText), findsOneWidget);
    expect(find.text('Breakdown'), findsNothing);
    expect(find.text('Plan One'), findsNothing);
  });

  testWidgets('lays out without overflow at a narrow width', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(width: 320));

    expect(tester.takeException(), isNull);
    expect(find.text('Plan One'), findsOneWidget);
  });
}
