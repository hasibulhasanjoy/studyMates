@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_colors.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/text_styles.dart';
import 'package:studymates/features/dashboard/domain/week_chart_data.dart';
import 'package:studymates/features/dashboard/presentation/widgets/week_chart_legend.dart';

WeekChartPlan _plan(String id, String name, int color) => WeekChartPlan(
  planId: id,
  planName: name,
  colorArgb: color,
  totalMs: const Duration(minutes: 30).inMilliseconds,
);

Future<void> _pumpLegend(
  WidgetTester tester,
  List<WeekChartPlan> plans, {
  double textScale = 1.0,
  double? width,
}) async {
  Widget child = WeekChartLegend(plans: plans);
  if (width != null) {
    child = SizedBox(width: width, child: child);
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Scaffold(
        body: Center(
          child: MediaQuery(
            data: MediaQueryData(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('shows one dot and name per plan in stack order', (
    WidgetTester tester,
  ) async {
    await _pumpLegend(tester, <WeekChartPlan>[
      _plan('p-b', 'Plan Beta', 0xFFF2705E),
      _plan('p-a', 'Plan Alpha', 0xFF5B5BD6),
    ]);

    expect(find.byKey(const ValueKey('week-chart-legend-dot-p-b')), findsOne);
    expect(find.byKey(const ValueKey('week-chart-legend-dot-p-a')), findsOne);
    expect(
      find.byKey(const ValueKey('week-chart-legend-name-p-b')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey('week-chart-legend-name-p-a')),
      findsOne,
    );

    final double betaX = tester
        .getTopLeft(find.byKey(const ValueKey('week-chart-legend-dot-p-b')))
        .dx;
    final double alphaX = tester
        .getTopLeft(find.byKey(const ValueKey('week-chart-legend-dot-p-a')))
        .dx;
    expect(betaX, lessThan(alphaX));

    final RichText beta = tester.widget<RichText>(
      find.byKey(const ValueKey('week-chart-legend-name-p-b')),
    );
    expect(beta.text.toPlainText(), 'Plan Beta');
    expect(
      beta.text.style?.color,
      lightTheme.extension<AppColors>()!.textSecondary,
    );
    expect(beta.text.style?.fontSize, AppTextStyles.label.fontSize);

    final Container dot = tester.widget<Container>(
      find.byKey(const ValueKey('week-chart-legend-dot-p-b')),
    );
    expect((dot.decoration! as BoxDecoration).color, const Color(0xFFF2705E));
  });

  testWidgets('empty plans render nothing', (WidgetTester tester) async {
    await _pumpLegend(tester, const <WeekChartPlan>[]);

    expect(tester.getSize(find.byType(WeekChartLegend)), Size.zero);
  });

  testWidgets('long names ellipsize at 320 width and 1.3 text scale', (
    WidgetTester tester,
  ) async {
    await _pumpLegend(
      tester,
      <WeekChartPlan>[
        _plan(
          'p-long',
          'A very long plan name that must ellipsize on a narrow screen',
          0xFF2BB5A0,
        ),
      ],
      width: 320,
      textScale: 1.3,
    );

    expect(tester.takeException(), isNull);
    final RichText name = tester.widget<RichText>(
      find.byKey(const ValueKey('week-chart-legend-name-p-long')),
    );
    expect(name.maxLines, 1);
    expect(name.overflow, TextOverflow.ellipsis);
    expect(tester.getSize(find.byType(WeekChartLegend)).width, 320);
  });
}
