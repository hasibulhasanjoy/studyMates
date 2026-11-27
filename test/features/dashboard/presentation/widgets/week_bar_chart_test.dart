@Timeout(Duration(seconds: 30))
library;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_colors.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/text_styles.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/week_chart_data.dart';
import 'package:studymates/features/dashboard/presentation/widgets/week_bar_chart.dart';
import 'package:studymates/features/dashboard/presentation/widgets/week_chart_formatters.dart';

const int _blue = 0xFF5B5BD6;
const int _coral = 0xFFF2705E;

WeekChartSegment _segment(String id, String name, int color, int minutes) =>
    WeekChartSegment(
      planId: id,
      planName: name,
      colorArgb: color,
      durationMs: Duration(minutes: minutes).inMilliseconds,
    );

WeekChartDay _day(
  DateTime date,
  List<WeekChartSegment> segments, {
  bool selected = false,
}) {
  int total = 0;
  for (final WeekChartSegment segment in segments) {
    total += segment.durationMs;
  }
  return WeekChartDay(
    date: date,
    totalMs: total,
    segments: segments,
    isSelectedEnd: selected,
  );
}

WeekChartData _data() => WeekChartData(
  days: <WeekChartDay>[
    _day(DateTime(2026, 11, 6), const <WeekChartSegment>[]),
    _day(DateTime(2026, 11, 7), const <WeekChartSegment>[]),
    _day(DateTime(2026, 11, 8), const <WeekChartSegment>[]),
    _day(DateTime(2026, 11, 9), <WeekChartSegment>[
      _segment('p-b', 'Plan Beta', _coral, 60),
    ]),
    _day(DateTime(2026, 11, 10), <WeekChartSegment>[
      _segment('p-b', 'Plan Beta', _coral, 60),
      _segment('p-a', 'Plan Alpha', _blue, 30),
    ]),
    _day(DateTime(2026, 11, 11), const <WeekChartSegment>[]),
    _day(DateTime(2026, 11, 12), <WeekChartSegment>[
      _segment('p-a', 'Plan Alpha', _blue, 45),
    ], selected: true),
  ],
  plans: const <WeekChartPlan>[
    WeekChartPlan(
      planId: 'p-b',
      planName: 'Plan Beta',
      colorArgb: _coral,
      totalMs: 7200000,
    ),
    WeekChartPlan(
      planId: 'p-a',
      planName: 'Plan Alpha',
      colorArgb: _blue,
      totalMs: 4500000,
    ),
  ],
);

Future<void> _pumpChart(
  WidgetTester tester, {
  required ValueChanged<DateTime> onDayTap,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(420, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(kSpace16),
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: WeekBarChart(
              data: _data(),
              onDayTap: onDayTap,
              animationDuration: Duration.zero,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

BarChartData _chartData(WidgetTester tester) =>
    tester.widget<BarChart>(find.byType(BarChart)).data;

Future<void> _pumpDefaultChart(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 380,
            child: WeekBarChart(data: _data(), onDayTap: (_) {}),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('uses the shared motion tokens by default', (
    WidgetTester tester,
  ) async {
    await _pumpDefaultChart(tester);

    final BarChart chart = tester.widget<BarChart>(find.byType(BarChart));
    expect(chart.duration, kMotionLong);
    expect(chart.curve, kMotionCurveTransition);
  });

  testWidgets('draws seven stacked bars with rounded tops and a soft grid', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _pumpChart(tester, onDayTap: (DateTime date) {});

    expect(find.text(kWeekChartTitle), findsOneWidget);
    expect(find.byType(WeekBarChart), findsOneWidget);
    expect(find.byKey(const Key('weekBarChart')), findsOneWidget);

    final BarChartData data = _chartData(tester);
    expect(data.barGroups, hasLength(7));
    expect(data.minY, 0);
    expect(data.maxY, 120);
    expect(data.gridData.show, isTrue);
    expect(data.gridData.drawVerticalLine, isFalse);
    expect(data.gridData.horizontalInterval, 30);
    expect(data.borderData.show, isFalse);
    expect(data.barGroups.map((BarChartGroupData g) => g.x.toInt()), <int>[
      0,
      1,
      2,
      3,
      4,
      5,
      6,
    ]);

    for (final BarChartGroupData group in data.barGroups) {
      expect(group.barRods, hasLength(1));
      final BarChartRodData rod = group.barRods.single;
      expect(rod.width, inInclusiveRange(20, 36));
      expect(rod.borderRadius!.topLeft.y, kStatsChartBarRadius);
      expect(rod.backDrawRodData.show, isTrue);
      expect(rod.backDrawRodData.toY, data.maxY);
    }

    final WeekChartDay tuesday = _data().days[4];
    final BarChartRodData tuesdayRod = data.barGroups[4].barRods.single;
    expect(tuesdayRod.toY, tuesday.totalMs / 60000);
    expect(tuesdayRod.rodStackItems, hasLength(2));
    expect(tuesdayRod.rodStackItems[0].fromY, 0);
    expect(tuesdayRod.rodStackItems[0].toY, 60);
    expect(tuesdayRod.rodStackItems[0].color, const Color(_coral));
    expect(tuesdayRod.rodStackItems[1].fromY, 60);
    expect(tuesdayRod.rodStackItems[1].toY, 90);
    expect(tuesdayRod.rodStackItems[1].color, const Color(_blue));
    expect(tuesdayRod.rodStackItems.last.toY, tuesdayRod.toY);

    final BarChartRodData emptyRod = data.barGroups[5].barRods.single;
    expect(emptyRod.toY, 0);
    expect(emptyRod.rodStackItems, isEmpty);

    expect(find.text('0'), findsOneWidget);
    expect(find.text('30m'), findsOneWidget);
    expect(find.text('1h'), findsOneWidget);
    expect(find.text('1h 30m'), findsOneWidget);
    expect(find.text('2h'), findsOneWidget);

    final Text monday = tester.widget<Text>(find.text('Mon'));
    expect(monday.style!.fontSize, AppTextStyles.label.fontSize);
    expect(
      monday.style!.color,
      lightTheme.extension<AppColors>()!.textSecondary,
    );
    final Text thursday = tester.widget<Text>(find.text('Thu'));
    expect(thursday.style!.color, lightTheme.colorScheme.primary);
    expect(thursday.style!.fontWeight, FontWeight.w600);

    expect(
      find.bySemanticsLabel(weekChartSemanticsLabel(_data())),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('press builds a total + plan tooltip and empty days say so', (
    WidgetTester tester,
  ) async {
    await _pumpChart(tester, onDayTap: (DateTime date) {});
    final BarChartData data = _chartData(tester);
    final BarTouchData touch = data.barTouchData;
    expect(touch.allowTouchBarBackDraw, isTrue);
    expect(touch.handleBuiltInTouches, isTrue);
    expect(touch.touchExtraThreshold.left, greaterThan(0));

    final BarTooltipItem item = touch.touchTooltipData.getTooltipItem(
      data.barGroups[4],
      4,
      data.barGroups[4].barRods.single,
      0,
    )!;
    final String text =
        item.text +
        (item.children ?? const <TextSpan>[])
            .map((TextSpan span) => span.text ?? '')
            .join();
    expect(text, contains('Tue, 10 Nov'));
    expect(text, contains('Total'));
    expect(text, contains('1h 30m'));
    expect(text, contains('Plan Beta'));
    expect(text, contains('Plan Alpha'));
    expect(
      touch.touchTooltipData.getTooltipColor(data.barGroups[4]),
      lightTheme.colorScheme.surfaceContainerHighest,
    );

    final BarTooltipItem empty = touch.touchTooltipData.getTooltipItem(
      data.barGroups[5],
      5,
      data.barGroups[5].barRods.single,
      0,
    )!;
    final String emptyText =
        empty.text +
        (empty.children ?? const <TextSpan>[])
            .map((TextSpan span) => span.text ?? '')
            .join();
    expect(emptyText, contains('Wed, 11 Nov'));
    expect(emptyText, contains(kWeekChartNoStudyLabel));
  });

  testWidgets('tapping a bar opens its day, including an empty day', (
    WidgetTester tester,
  ) async {
    final List<DateTime> tapped = <DateTime>[];
    await _pumpChart(tester, onDayTap: tapped.add);

    final Rect chartRect = tester.getRect(
      find.byKey(const Key('weekBarChart')),
    );
    final BarChartData data = _chartData(tester);
    final double rodWidth = data.barGroups.first.barRods.single.width;
    final double plotWidth = chartRect.width - kStatsChartYAxisWidth;
    final double gap = (plotWidth - (7 * rodWidth)) / 8;
    double xFor(int index) =>
        chartRect.left +
        kStatsChartYAxisWidth +
        gap +
        (rodWidth / 2) +
        (index * (rodWidth + gap));
    final double y = chartRect.top + (chartRect.height / 2);

    await tester.tapAt(Offset(xFor(4), y));
    await tester.pump();
    expect(tapped, <DateTime>[DateTime(2026, 11, 10)]);

    await tester.tapAt(Offset(xFor(6), y));
    await tester.pump();
    expect(tapped.last, DateTime(2026, 11, 12));
    expect(tapped, hasLength(2));

    await tester.dragFrom(Offset(xFor(4), y), const Offset(0, -50));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tapped, hasLength(2));

    await tester.longPressAt(Offset(xFor(4), y));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tapped, hasLength(2));
  });

  testWidgets('keeps axis labels readable at 1.3 text scale on 320 width', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpace16),
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: WeekBarChart(
                data: _data(),
                onDayTap: (DateTime date) {},
                animationDuration: Duration.zero,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.text('2h'), findsOneWidget);
    expect(find.text('1h 30m'), findsOneWidget);
    final Text thursday = tester.widget<Text>(find.text('Thu'));
    expect(thursday.style!.fontSize, AppTextStyles.label.fontSize);
  });
}
