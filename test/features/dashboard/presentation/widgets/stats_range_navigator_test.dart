import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_range_navigator.dart';

Widget harness({
  required String label,
  required bool canGoNext,
  required VoidCallback onPrevious,
  required VoidCallback onNext,
}) {
  return MaterialApp(
    theme: lightTheme,
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kScreenPaddingH),
        child: StatsRangeNavigator(
          label: label,
          canGoNext: canGoNext,
          onPrevious: onPrevious,
          onNext: onNext,
        ),
      ),
    ),
  );
}

IconButton buttonWithTooltip(WidgetTester tester, String tooltip) {
  return tester.widget<IconButton>(
    find.ancestor(
      of: find.byTooltip(tooltip),
      matching: find.byType(IconButton),
    ),
  );
}

void main() {
  testWidgets('shows the supplied label', (WidgetTester tester) async {
    await tester.pumpWidget(
      harness(
        label: '3 – 9 Nov',
        canGoNext: true,
        onPrevious: () {},
        onNext: () {},
      ),
    );

    expect(find.text('3 – 9 Nov'), findsOneWidget);
  });

  testWidgets('previous is always enabled and reports taps', (
    WidgetTester tester,
  ) async {
    int previousTaps = 0;
    await tester.pumpWidget(
      harness(
        label: 'Today',
        canGoNext: false,
        onPrevious: () => previousTaps++,
        onNext: () {},
      ),
    );

    expect(buttonWithTooltip(tester, 'Previous').onPressed, isNotNull);
    await tester.tap(find.byTooltip('Previous'));
    expect(previousTaps, 1);
  });

  testWidgets('next reports taps while the range is in the past', (
    WidgetTester tester,
  ) async {
    int nextTaps = 0;
    await tester.pumpWidget(
      harness(
        label: 'Yesterday',
        canGoNext: true,
        onPrevious: () {},
        onNext: () => nextTaps++,
      ),
    );

    expect(buttonWithTooltip(tester, 'Next').onPressed, isNotNull);
    await tester.tap(find.byTooltip('Next'));
    expect(nextTaps, 1);
  });

  testWidgets('next is disabled when the range reaches today', (
    WidgetTester tester,
  ) async {
    int nextTaps = 0;
    await tester.pumpWidget(
      harness(
        label: 'Today',
        canGoNext: false,
        onPrevious: () {},
        onNext: () => nextTaps++,
      ),
    );

    expect(buttonWithTooltip(tester, 'Next').onPressed, isNull);
    await tester.tap(find.byTooltip('Next'), warnIfMissed: false);
    expect(nextTaps, 0);
  });

  testWidgets('both arrows meet the minimum touch target', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(
        label: 'November 2026',
        canGoNext: true,
        onPrevious: () {},
        onNext: () {},
      ),
    );

    for (final String tooltip in ['Previous', 'Next']) {
      final Size size = tester.getSize(find.byTooltip(tooltip));
      expect(size.width, greaterThanOrEqualTo(kMinTouchTarget));
      expect(size.height, greaterThanOrEqualTo(kMinTouchTarget));
    }
  });
}
