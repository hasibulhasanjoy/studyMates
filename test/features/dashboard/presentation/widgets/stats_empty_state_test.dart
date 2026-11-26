import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_empty_state.dart';

Widget harness(StatsRangeKind mode, VoidCallback onAddSession) {
  return MaterialApp(
    theme: lightTheme,
    home: Scaffold(
      body: StatsEmptyState(mode: mode, onAddSession: onAddSession),
    ),
  );
}

void main() {
  testWidgets('Day copy names the day', (WidgetTester tester) async {
    await tester.pumpWidget(harness(StatsRangeKind.day, () {}));

    expect(find.text('No sessions on this day'), findsOneWidget);
    expect(find.text('Sessions you finish will show up here.'), findsOneWidget);
  });

  testWidgets('Week and Month copy name their range', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(StatsRangeKind.week, () {}));
    expect(find.text('No sessions this week'), findsOneWidget);

    await tester.pumpWidget(harness(StatsRangeKind.month, () {}));
    expect(find.text('No sessions this month'), findsOneWidget);
  });

  testWidgets('Add session reports one tap', (WidgetTester tester) async {
    int taps = 0;
    await tester.pumpWidget(harness(StatsRangeKind.day, () => taps++));

    await tester.tap(find.text('Add session'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('the action meets the minimum touch target', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(StatsRangeKind.day, () {}));

    final Size size = tester.getSize(find.byType(FilledButton));
    expect(size.height, greaterThanOrEqualTo(kMinTouchTarget));
  });
}
