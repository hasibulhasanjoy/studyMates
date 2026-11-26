@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/day_detail.dart';
import 'package:studymates/features/dashboard/presentation/widgets/day_subject_bar.dart';
import 'package:studymates/features/logs/presentation/log_formatters.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';

DayBarSegment segment({
  String planId = 'p1',
  String? subjectId = 'math',
  String label = 'Math',
  String planName = 'Plan Alpha',
  int planColor = 0xFF5B5BD6,
  int? subjectColor,
  required int minutes,
}) {
  return DayBarSegment(
    planId: planId,
    subjectId: subjectId,
    label: label,
    planName: planName,
    planColor: planColor,
    subjectColor: subjectColor,
    total: Duration(minutes: minutes),
  );
}

Future<void> pumpBar(
  WidgetTester tester, {
  required List<DayBarSegment> segments,
  required Duration total,
  double width = 360,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: DaySubjectBar(segments: segments, total: total),
          ),
        ),
      ),
    ),
  );
}

Expanded flexOf(WidgetTester tester, String key) {
  return tester.widget<Expanded>(
    find.ancestor(
      of: find.byKey(ValueKey<String>(key)),
      matching: find.byType(Expanded),
    ),
  );
}

Color colorOf(WidgetTester tester, String key) {
  return tester
      .widget<ColoredBox>(find.byKey(ValueKey<String>(key)))
      .color;
}

void main() {
  testWidgets('draws proportional segments and a labelled legend', (
    WidgetTester tester,
  ) async {
    final List<DayBarSegment> segments = <DayBarSegment>[
      segment(
        subjectId: 'math',
        label: 'Math',
        subjectColor: 0xFF00AA00,
        minutes: 60,
      ),
      segment(
        subjectId: null,
        label: 'No subject',
        planName: 'Plan Alpha',
        minutes: 30,
      ),
      segment(
        planId: 'p2',
        planName: 'Plan Beta',
        planColor: 0xFFF2705E,
        subjectId: 'english',
        label: 'English',
        minutes: 10,
      ),
    ];

    await pumpBar(
      tester,
      segments: segments,
      total: const Duration(minutes: 100),
    );

    expect(find.byType(ClipRRect), findsOneWidget);
    expect(tester.getSize(find.byType(ClipRRect)).height, kDayBarHeight);

    expect(flexOf(tester, 'day-bar-segment-p1-math').flex, 60 * 60);
    expect(flexOf(tester, 'day-bar-segment-p1-none').flex, 30 * 60);
    expect(flexOf(tester, 'day-bar-segment-p2-english').flex, 10 * 60);

    expect(
      colorOf(tester, 'day-bar-segment-p1-math'),
      const Color(0xFF00AA00),
    );
    expect(
      colorOf(tester, 'day-bar-segment-p1-none'),
      const Color(0xFF5B5BD6),
    );
    expect(
      colorOf(tester, 'day-bar-segment-p2-english'),
      Color(subjectDisplayColor(0xFFF2705E, null)),
    );

    expect(find.text('Math'), findsOneWidget);
    expect(find.text('No subject'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('1h 0m'), findsOneWidget);
    expect(find.text('30m'), findsOneWidget);
    expect(find.text('10m'), findsOneWidget);

    final semantics = tester.getSemantics(find.byType(DaySubjectBar));
    expect(semantics.label, contains('Subject breakdown'));
    expect(semantics.label, contains('Math 1h'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('prefixes duplicate labels with the plan name', (
    WidgetTester tester,
  ) async {
    final List<DayBarSegment> segments = <DayBarSegment>[
      segment(minutes: 30),
      segment(
        planId: 'p2',
        label: 'Math',
        planName: 'Plan Beta',
        planColor: 0xFFF2705E,
        subjectId: 'math',
        subjectColor: 0xFF0000AA,
        minutes: 20,
      ),
    ];

    await pumpBar(
      tester,
      segments: segments,
      total: const Duration(minutes: 50),
    );

    expect(
      find.text('Plan Alpha $kLogBreadcrumbSeparator Math'),
      findsOneWidget,
    );
    expect(
      find.text('Plan Beta $kLogBreadcrumbSeparator Math'),
      findsOneWidget,
    );
    expect(find.text('Math'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('day-bar-segment-p1-math')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('day-bar-segment-p2-math')),
      findsOneWidget,
    );
  });

  testWidgets('renders nothing when the day has no time', (
    WidgetTester tester,
  ) async {
    await pumpBar(
      tester,
      segments: const <DayBarSegment>[],
      total: Duration.zero,
    );

    expect(
      find.byKey(const ValueKey<String>('day-bar-segment-p1-math')),
      findsNothing,
    );
    expect(find.byType(Wrap), findsNothing);
    expect(find.byType(ClipRRect), findsNothing);

    await pumpBar(
      tester,
      segments: <DayBarSegment>[segment(minutes: 0)],
      total: Duration.zero,
    );

    expect(
      find.byKey(const ValueKey<String>('day-bar-segment-p1-math')),
      findsNothing,
    );
    expect(find.byType(Wrap), findsNothing);
  });

  testWidgets('long legend labels ellipsize at 320 without overflowing', (
    WidgetTester tester,
  ) async {
    final List<DayBarSegment> segments = <DayBarSegment>[
      segment(
        label: 'An Extremely Long Subject Name That Must Ellipsize',
        planName: 'An Extremely Long Plan Name',
        minutes: 10,
      ),
    ];

    await pumpBar(
      tester,
      segments: segments,
      total: const Duration(minutes: 10),
      width: 320,
    );

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey<String>('day-bar-segment-p1-math')),
      findsOneWidget,
    );
  });
}
