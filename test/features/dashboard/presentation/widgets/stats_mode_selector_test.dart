import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/stats_range.dart';
import 'package:studymates/features/dashboard/presentation/widgets/stats_mode_selector.dart';

Widget harness({
  required StatsRangeKind selected,
  required ValueChanged<StatsRangeKind> onChanged,
}) {
  return MaterialApp(
    theme: lightTheme,
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(kScreenPaddingH),
        child: StatsModeSelector(selected: selected, onChanged: onChanged),
      ),
    ),
  );
}

void main() {
  testWidgets('shows Day, Week and Month in order', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(selected: StatsRangeKind.day, onChanged: (_) {}),
    );

    final List<String> labels = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text text) => text.data ?? '')
        .toList();
    expect(labels, ['Day', 'Week', 'Month']);
  });

  testWidgets('tapping a mode reports it', (WidgetTester tester) async {
    StatsRangeKind? tapped;
    await tester.pumpWidget(
      harness(
        selected: StatsRangeKind.day,
        onChanged: (StatsRangeKind kind) => tapped = kind,
      ),
    );

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(tapped, StatsRangeKind.week);

    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(tapped, StatsRangeKind.month);
  });

  testWidgets('the selected mode is the only filled segment', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(selected: StatsRangeKind.week, onChanged: (_) {}),
    );
    final ColorScheme scheme = lightTheme.colorScheme;

    ShapeDecoration decorationFor(String label) {
      final AnimatedContainer container = tester.widget<AnimatedContainer>(
        find.ancestor(
          of: find.text(label),
          matching: find.byType(AnimatedContainer),
        ),
      );
      return container.decoration! as ShapeDecoration;
    }

    expect(decorationFor('Week').color, scheme.surface);
    expect(decorationFor('Day').color, isNull);
    expect(decorationFor('Month').color, isNull);
  });

  testWidgets('every segment meets the minimum touch target', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(selected: StatsRangeKind.day, onChanged: (_) {}),
    );

    for (final String label in ['Day', 'Week', 'Month']) {
      final Size size = tester.getSize(
        find.ancestor(of: find.text(label), matching: find.byType(InkWell)),
      );
      expect(size.height, greaterThanOrEqualTo(kMinTouchTarget));
    }
  });

  testWidgets('marks the selected segment for accessibility', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      harness(selected: StatsRangeKind.month, onChanged: (_) {}),
    );

    final SemanticsNode month = tester.getSemantics(find.text('Month'));
    final SemanticsNode day = tester.getSemantics(find.text('Day'));
    expect(month.flagsCollection.isSelected, Tristate.isTrue);
    expect(day.flagsCollection.isSelected, Tristate.isFalse);
    handle.dispose();
  });
}
