@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/month_heatmap_data.dart';
import 'package:studymates/features/dashboard/presentation/heatmap_palette.dart';
import 'package:studymates/features/dashboard/presentation/widgets/month_heatmap.dart';

int minutes(int value) => Duration(minutes: value).inMilliseconds;

MonthHeatmapData monthData({
  required int year,
  required int month,
  required DateTime today,
  Map<int, int> totals = const <int, int>{},
}) {
  return buildMonthHeatmap(
    month: DateTime(year, month, 1),
    dayTotalsMs: <DateTime, int>{
      for (final MapEntry<int, int> entry in totals.entries)
        DateTime(year, month, entry.key): minutes(entry.value),
    },
    today: today,
  );
}

Finder dayCells() {
  return find.byWidgetPredicate((Widget widget) {
    final Key? key = widget.key;
    if (key is! ValueKey<String>) return false;
    final String value = key.value;
    return value.startsWith('heatmap-day-') && !value.endsWith('-box');
  });
}

Finder weekdayHeaders() {
  return find.byWidgetPredicate((Widget widget) {
    final Key? key = widget.key;
    return key is ValueKey<String> &&
        key.value.startsWith('heatmap-weekday-');
  });
}

Widget harness(
  MonthHeatmapData data, {
  ThemeData? theme,
  ValueChanged<DateTime>? onDayTap,
}) {
  return MaterialApp(
    theme: theme ?? lightTheme,
    home: Scaffold(
      body: Builder(
        builder: (BuildContext context) {
          return MediaQuery(
            data: MediaQuery.of(context),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(kScreenPaddingH),
              child: MonthHeatmap(
                data: data,
                onDayTap: onDayTap ?? (DateTime date) {},
              ),
            ),
          );
        },
      ),
    ),
  );
}

Widget scaledHarness(MonthHeatmapData data, double scale) {
  return MaterialApp(
    theme: lightTheme,
    home: Scaffold(
      body: Builder(
        builder: (BuildContext context) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(kScreenPaddingH),
              child: MonthHeatmap(
                data: data,
                onDayTap: (DateTime date) {},
              ),
            ),
          );
        },
      ),
    ),
  );
}

Material cellBox(WidgetTester tester, String dateKey) {
  return tester.widget<Material>(
    find.byKey(ValueKey<String>('heatmap-day-$dateKey-box')),
  );
}

SemanticsNode cellSemantics(WidgetTester tester, String dateKey) {
  return tester.getSemantics(
    find
        .descendant(
          of: find.byKey(ValueKey<String>('heatmap-day-$dateKey')),
          matching: find.byType(Semantics),
        )
        .first,
  );
}

void main() {
  testWidgets('renders seven weekday headers and one cell per day of month', (
    WidgetTester tester,
  ) async {
    final MonthHeatmapData november = monthData(
      year: 2026,
      month: 11,
      today: DateTime(2026, 11, 15),
    );
    await tester.pumpWidget(harness(november));

    expect(weekdayHeaders(), findsNWidgets(7));
    expect(dayCells(), findsNWidgets(30));
    for (int i = 0; i < november.weekdayOrder.length; i++) {
      final int weekday = november.weekdayOrder[i];
      final Text header = tester.widget<Text>(
        find.byKey(ValueKey<String>('heatmap-weekday-$weekday')),
      );
      expect(header.data, heatmapWeekdayLabel(weekday));
    }

    final MonthHeatmapData february = monthData(
      year: 2028,
      month: 2,
      today: DateTime(2028, 2, 10),
    );
    await tester.pumpWidget(harness(february));
    expect(dayCells(), findsNWidgets(29));
    expect(weekdayHeaders(), findsNWidgets(7));
  });

  testWidgets('busiest day is the darkest cell and an empty day is base', (
    WidgetTester tester,
  ) async {
    final ColorScheme scheme = lightTheme.colorScheme;
    final MonthHeatmapData data = monthData(
      year: 2026,
      month: 11,
      today: DateTime(2026, 11, 15),
      totals: <int, int>{10: 150},
    );
    await tester.pumpWidget(harness(data));

    expect(cellBox(tester, '2026-11-10').color, heatmapCellColor(scheme, 4));
    expect(cellBox(tester, '2026-11-10').color, scheme.primary);
    expect(cellBox(tester, '2026-11-11').color, heatmapCellColor(scheme, 0));
    expect(cellBox(tester, '2026-11-11').color, scheme.surfaceContainerHighest);
  });

  testWidgets('taps past and today but ignores future and blank cells', (
    WidgetTester tester,
  ) async {
    final List<DateTime> tapped = <DateTime>[];
    final MonthHeatmapData data = monthData(
      year: 2026,
      month: 11,
      today: DateTime(2026, 11, 15),
    );
    await tester.pumpWidget(
      harness(data, onDayTap: (DateTime date) => tapped.add(date)),
    );

    await tester.tap(find.byKey(const ValueKey<String>('heatmap-day-2026-11-10')));
    await tester.pump();
    expect(tapped, <DateTime>[DateTime(2026, 11, 10)]);

    await tester.tap(find.byKey(const ValueKey<String>('heatmap-day-2026-11-15')));
    await tester.pump();
    expect(tapped, <DateTime>[DateTime(2026, 11, 10), DateTime(2026, 11, 15)]);

    await tester.tap(find.byKey(const ValueKey<String>('heatmap-day-2026-11-20')));
    await tester.pump();
    expect(tapped, hasLength(2));

    final Rect firstRealDay = tester.getRect(
      find.byKey(const ValueKey<String>('heatmap-day-2026-11-01')),
    );
    await tester.tapAt(
      Offset(firstRealDay.left - firstRealDay.width, firstRealDay.center.dy),
    );
    await tester.pump();
    expect(tapped, hasLength(2));
  });

  testWidgets('semantics label carries the day, duration, empty and today', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final MonthHeatmapData data = monthData(
      year: 2026,
      month: 11,
      today: DateTime(2026, 11, 15),
      totals: <int, int>{10: 150},
    );
    await tester.pumpWidget(harness(data));

    final SemanticsNode studied = cellSemantics(tester, '2026-11-10');
    expect(studied.label, 'Tue 10 Nov, 2h 30m');

    final SemanticsNode empty = cellSemantics(tester, '2026-11-11');
    expect(empty.label, 'Wed 11 Nov, no study');

    final SemanticsNode today = cellSemantics(tester, '2026-11-15');
    expect(today.label, 'Sun 15 Nov, no study, today');

    final SemanticsNode future = cellSemantics(tester, '2026-11-20');
    expect(future.flagsCollection.isButton, isFalse);
    expect(studied.flagsCollection.isButton, isTrue);
    handle.dispose();
  });

  testWidgets('today has the amber outline and other days do not', (
    WidgetTester tester,
  ) async {
    final ColorScheme scheme = lightTheme.colorScheme;
    final MonthHeatmapData data = monthData(
      year: 2026,
      month: 11,
      today: DateTime(2026, 11, 15),
    );
    await tester.pumpWidget(harness(data));

    final ShapeBorder? todayShape = cellBox(tester, '2026-11-15').shape;
    final ShapeBorder? otherShape = cellBox(tester, '2026-11-14').shape;
    expect(todayShape, isA<RoundedRectangleBorder>());
    expect(otherShape, isA<RoundedRectangleBorder>());
    final RoundedRectangleBorder todayBorder =
        todayShape as RoundedRectangleBorder;
    final RoundedRectangleBorder otherBorder =
        otherShape as RoundedRectangleBorder;
    expect(todayBorder.side.color, scheme.tertiary);
    expect(todayBorder.side.width, kHeatmapTodayBorderWidth);
    expect(otherBorder.side.style, BorderStyle.none);
  });

  testWidgets('renders in light and dark themes without exceptions', (
    WidgetTester tester,
  ) async {
    final MonthHeatmapData data = monthData(
      year: 2026,
      month: 11,
      today: DateTime(2026, 11, 15),
      totals: <int, int>{10: 150, 11: 40},
    );
    await tester.pumpWidget(harness(data, theme: lightTheme));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(harness(data, theme: darkTheme));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(cellBox(tester, '2026-11-10').color,
        heatmapCellColor(darkTheme.colorScheme, 4));
  });

  testWidgets('no overflow and every cell keeps the 48dp height at 1.3x', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final MonthHeatmapData data = monthData(
      year: 2026,
      month: 11,
      today: DateTime(2026, 11, 15),
      totals: <int, int>{10: 150, 11: 40},
    );
    await tester.pumpWidget(scaledHarness(data, 1.3));
    await tester.pump();

    expect(tester.takeException(), isNull);
    final Finder cells = dayCells();
    expect(cells, findsNWidgets(30));
    for (final Element element in cells.evaluate()) {
      final Size size = tester.getSize(find.byWidget(element.widget));
      expect(size.height, greaterThanOrEqualTo(kMinTouchTarget));
    }
  });

  testWidgets('empty month shows the supportive line, a studied month does not', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      harness(
        monthData(
          year: 2026,
          month: 11,
          today: DateTime(2026, 11, 15),
        ),
      ),
    );
    expect(find.text(kMonthHeatmapEmptyText), findsOneWidget);
    expect(dayCells(), findsNWidgets(30));

    await tester.pumpWidget(
      harness(
        monthData(
          year: 2026,
          month: 11,
          today: DateTime(2026, 11, 15),
          totals: <int, int>{10: 150},
        ),
      ),
    );
    expect(find.text(kMonthHeatmapEmptyText), findsNothing);
  });

  testWidgets('legend shows Less, five swatches and More', (
    WidgetTester tester,
  ) async {
    final MonthHeatmapData data = monthData(
      year: 2026,
      month: 11,
      today: DateTime(2026, 11, 15),
      totals: <int, int>{10: 150},
    );
    await tester.pumpWidget(harness(data));

    expect(find.text(kMonthHeatmapLessLabel), findsOneWidget);
    expect(find.text(kMonthHeatmapMoreLabel), findsOneWidget);
    for (int level = 0; level <= kHeatmapMaxLevel; level++) {
      expect(
        find.byKey(ValueKey<String>('heatmap-legend-$level')),
        findsOneWidget,
      );
    }
  });
}
