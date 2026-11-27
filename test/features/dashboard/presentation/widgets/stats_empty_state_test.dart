import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/core/widgets/app_empty_state.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_empty_state.dart';

Widget harness(
  StatsRangeKind mode, {
  bool containsToday = false,
  VoidCallback? onAction,
}) {
  return MaterialApp(
    theme: lightTheme,
    home: Scaffold(
      body: StatsEmptyState(
        mode: mode,
        containsToday: containsToday,
        onAction: onAction ?? () {},
      ),
    ),
  );
}

void main() {
  testWidgets('Day copy depends on whether today is the selected day', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(StatsRangeKind.day, containsToday: true));
    expect(find.text(EmptyStateCopy.statsDayToday), findsOneWidget);
    expect(find.text(EmptyStateCopy.startStudying), findsOneWidget);

    await tester.pumpWidget(harness(StatsRangeKind.day));
    expect(find.text(EmptyStateCopy.statsDayOther), findsOneWidget);
    expect(find.text(EmptyStateCopy.goToToday), findsOneWidget);
  });

  testWidgets('Week and Month copy name their range', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(StatsRangeKind.week));
    expect(find.text(EmptyStateCopy.statsWeek), findsOneWidget);
    expect(find.text(EmptyStateCopy.goToToday), findsOneWidget);

    await tester.pumpWidget(harness(StatsRangeKind.month));
    expect(find.text(EmptyStateCopy.statsMonth), findsOneWidget);
    expect(find.byIcon(Icons.calendar_month), findsOneWidget);
  });

  testWidgets('the action reports one tap', (WidgetTester tester) async {
    int taps = 0;
    await tester.pumpWidget(
      harness(StatsRangeKind.week, containsToday: true, onAction: () => taps++),
    );

    await tester.tap(find.text(EmptyStateCopy.startStudying));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('the action meets the minimum touch target', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(StatsRangeKind.day));

    final Size size = tester.getSize(find.byType(FilledButton));
    expect(size.height, greaterThanOrEqualTo(kMinTouchTarget));
  });

  testWidgets('renders inside the shared empty state without exceptions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(StatsRangeKind.month));
    expect(find.byType(AppEmptyState), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
