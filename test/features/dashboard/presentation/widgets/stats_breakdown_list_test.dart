import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymate/core/theme/app_theme.dart';
import 'package:studymate/core/theme/tokens.dart';
import 'package:studymate/features/dashboard/domain/stats_breakdown.dart';
import 'package:studymate/features/dashboard/presentation/widgets/stats_breakdown_list.dart';

BreakdownRow row({
  required String id,
  required String name,
  required int minutes,
  required double fraction,
  required int percent,
  int color = 0xFF5B5BD6,
  bool noSubject = false,
}) {
  return BreakdownRow(
    id: id,
    name: name,
    colorValue: color,
    duration: Duration(minutes: minutes),
    fraction: fraction,
    percent: percent,
    isNoSubject: noSubject,
  );
}

final List<PlanBreakdown> fixture = <PlanBreakdown>[
  PlanBreakdown(
    row: row(
      id: 'a',
      name: 'Plan Alpha',
      minutes: 60,
      fraction: 0.6,
      percent: 60,
    ),
    subjects: <BreakdownRow>[
      row(
        id: 'a-math',
        name: 'Math',
        minutes: 40,
        fraction: 40 / 60,
        percent: 67,
        color: 0xFF2BB5A0,
      ),
      row(
        id: 'a:no-subject',
        name: kNoSubjectLabel,
        minutes: 20,
        fraction: 20 / 60,
        percent: 33,
        noSubject: true,
      ),
    ],
  ),
  PlanBreakdown(
    row: row(
      id: 'b',
      name: 'Plan Beta',
      minutes: 40,
      fraction: 0.4,
      percent: 40,
      color: 0xFFF2705E,
    ),
    subjects: <BreakdownRow>[
      row(
        id: 'b-eng',
        name: 'English',
        minutes: 40,
        fraction: 1,
        percent: 100,
        color: 0xFF4DA3F0,
      ),
    ],
  ),
];

Widget harness(List<PlanBreakdown> plans) {
  return MaterialApp(
    theme: lightTheme,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(kScreenPaddingH),
        child: StatsBreakdownList(plans: plans),
      ),
    ),
  );
}

void main() {
  testWidgets('shows plans and hides subjects until the plan is tapped', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(fixture));

    expect(find.text('Plan Alpha'), findsOneWidget);
    expect(find.text('Plan Beta'), findsOneWidget);
    expect(find.text('1h 0m'), findsOneWidget);
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('Math'), findsNothing);
    expect(find.text('English'), findsNothing);
  });

  testWidgets('tapping a plan expands its subjects, including No subject', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(fixture));

    await tester.tap(find.text('Plan Alpha'));
    await tester.pump();

    expect(find.text('Math'), findsOneWidget);
    expect(find.text(kNoSubjectLabel), findsOneWidget);
    // Math's 40m plus Plan Beta's own 40m row.
    expect(find.text('40m'), findsNWidgets(2));
    expect(find.text('20m'), findsOneWidget);
    expect(find.text('67%'), findsOneWidget);
    expect(find.text('33%'), findsOneWidget);
    expect(find.text('English'), findsNothing);

    await tester.tap(find.text('Plan Beta'));
    await tester.pump();
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Math'), findsOneWidget);

    await tester.tap(find.text('Plan Alpha'));
    await tester.pump();
    expect(find.text('Math'), findsNothing);
    expect(find.text('English'), findsOneWidget);
  });

  testWidgets(
    'No subject uses the neutral colour, other rows use stored ARGB',
    (WidgetTester tester) async {
      await tester.pumpWidget(harness(fixture));
      await tester.tap(find.text('Plan Alpha'));
      await tester.pump();

      Color dotColor(String id) {
        final Container dot = tester.widget<Container>(
          find.byKey(ValueKey<String>('stats-row-dot-$id')),
        );
        final BoxDecoration decoration = dot.decoration! as BoxDecoration;
        return decoration.color!;
      }

      expect(dotColor('a-math'), const Color(0xFF2BB5A0));
      expect(dotColor('a:no-subject'), lightTheme.colorScheme.onSurfaceVariant);
    },
  );

  testWidgets('bars follow the exact plan and subject fractions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(fixture));

    FractionallySizedBox bar(String id) {
      return tester.widget<FractionallySizedBox>(
        find.byKey(ValueKey<String>('stats-percent-bar-$id')),
      );
    }

    expect(bar('a').widthFactor, 0.6);
    expect(bar('b').widthFactor, 0.4);

    await tester.tap(find.text('Plan Alpha'));
    await tester.pump();
    expect(bar('a-math').widthFactor, closeTo(40 / 60, 1e-9));
    expect(bar('a:no-subject').widthFactor, closeTo(20 / 60, 1e-9));
  });

  testWidgets('each bar paints a visible fill of the exact fraction', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(fixture));

    Finder fill(String id) => find.descendant(
      of: find.byKey(ValueKey<String>('stats-percent-bar-$id')),
      matching: find.byType(ColoredBox),
    );

    // A fraction without pixels is an invisible bar: the fill has to be as
    // tall as the track and as wide as the share it represents.
    expect(tester.getSize(fill('a')).height, kStatsPercentBarHeight);
    expect(tester.getSize(fill('b')).height, kStatsPercentBarHeight);
    expect(tester.getSize(fill('a')).width, greaterThan(0));
    expect(
      tester.getSize(fill('a')).width / tester.getSize(fill('b')).width,
      closeTo(0.6 / 0.4, 1e-6),
    );
    expect(
      tester.widget<ColoredBox>(fill('a')).color,
      const Color(0xFF5B5BD6),
    );
  });

  testWidgets('an empty breakdown renders nothing', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness(const <PlanBreakdown>[]));

    expect(find.byType(Card), findsNothing);
    expect(find.byType(Text), findsNothing);
  });
}
