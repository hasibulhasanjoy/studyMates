import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/core/widgets/animated_duration_text.dart';
import 'package:studymates/features/dashboard/domain/stats_summary.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_summary_cards.dart';

Widget harness(StatsSummary summary) {
  return MaterialApp(
    theme: lightTheme,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(kScreenPaddingH),
        child: StatsSummaryCards(summary: summary),
      ),
    ),
  );
}

void main() {
  testWidgets('Day shows the total and the session count', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(
        const DaySummary(
          total: Duration(hours: 1, minutes: 30),
          sessionCount: 2,
        ),
      ),
    );

    expect(find.text('0m'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Total'), findsOneWidget);
    expect(find.text('1h 30m'), findsOneWidget);
    expect(find.text('2 sessions'), findsOneWidget);
  });

  testWidgets('Day uses the singular for one session', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(const DaySummary(total: Duration(minutes: 40), sessionCount: 1)),
    );

    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('40m'), findsOneWidget);
    expect(find.text('1 session'), findsOneWidget);
  });

  testWidgets('empty Day shows 0m and an em dash', (WidgetTester tester) async {
    await tester.pumpWidget(
      harness(const DaySummary(total: Duration.zero, sessionCount: 0)),
    );

    expect(find.text('0m'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('Week shows Total, Daily average and Best day', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(
        const WeekSummary(
          total: Duration(hours: 2, minutes: 30),
          dailyAverage: Duration(hours: 1, minutes: 15),
          bestDay: DateOnly(2026, 11, 5),
          bestDayTotal: Duration(hours: 1, minutes: 30),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Total'), findsOneWidget);
    expect(find.text('Daily average'), findsOneWidget);
    expect(find.text('Best day'), findsOneWidget);
    expect(find.text('2h 30m'), findsOneWidget);
    expect(find.text('1h 15m'), findsOneWidget);
    expect(find.text('Thu 5 Nov'), findsOneWidget);
    expect(find.text('1h 30m'), findsOneWidget);
  });

  testWidgets('empty Week keeps 0m and uses em dashes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(
        const WeekSummary(
          total: Duration.zero,
          dailyAverage: Duration.zero,
          bestDay: null,
          bestDayTotal: null,
        ),
      ),
    );

    expect(find.text('0m'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(2));
  });

  testWidgets('Month shows the month total', (WidgetTester tester) async {
    await tester.pumpWidget(
      harness(const MonthSummary(total: Duration(minutes: 125))),
    );

    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Total'), findsOneWidget);
    expect(find.text('2h 5m'), findsOneWidget);
  });

  testWidgets('the count-up announces the final value', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      harness(
        const DaySummary(
          total: Duration(hours: 1, minutes: 30),
          sessionCount: 1,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));

    final SemanticsNode node = tester.getSemantics(
      find.byType(AnimatedDurationText),
    );
    expect(node.label, contains('1h 30m'));
    handle.dispose();
  });

  testWidgets('the week cards share one height', (WidgetTester tester) async {
    await tester.pumpWidget(
      harness(
        const WeekSummary(
          total: Duration(hours: 2, minutes: 30),
          dailyAverage: Duration(hours: 1, minutes: 15),
          bestDay: DateOnly(2026, 11, 5),
          bestDayTotal: Duration(hours: 1, minutes: 30),
        ),
      ),
    );

    final Finder cards = find.byType(Card);
    expect(cards, findsNWidgets(3));
    final double firstHeight = tester.getSize(cards.first).height;
    for (int i = 1; i < 3; i++) {
      expect(tester.getSize(cards.at(i)).height, firstHeight);
    }
  });
}
