import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/plan_sparkline.dart';
import 'package:studymates/features/dashboard/presentation/providers/entity_totals_providers.dart';
import 'package:studymates/features/dashboard/presentation/widgets/study_sparkline.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/presentation/widgets/plan_total_header.dart';

void main() {
  group('T-10 step 4: PlanTotalHeader', () {
    final plan = Plan(
      id: 'plan-1',
      name: 'BCS',
      color: kSubjectTeal.toARGB32(),
      icon: 'book',
      isArchived: false,
      isDefault: false,
      createdAt: 0,
      updatedAt: 0,
    );

    const List<SparklinePoint> week = <SparklinePoint>[
      SparklinePoint(studyDay: DateOnly(2026, 11, 3), durationMs: 0),
      SparklinePoint(studyDay: DateOnly(2026, 11, 4), durationMs: 1800000),
      SparklinePoint(studyDay: DateOnly(2026, 11, 5), durationMs: 0),
      SparklinePoint(studyDay: DateOnly(2026, 11, 6), durationMs: 0),
      SparklinePoint(studyDay: DateOnly(2026, 11, 7), durationMs: 0),
      SparklinePoint(studyDay: DateOnly(2026, 11, 8), durationMs: 0),
      SparklinePoint(studyDay: DateOnly(2026, 11, 9), durationMs: 3600000),
    ];

    testWidgets('shows the plan name and the total from the provider', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          PlanTotalHeader(plan: plan),
          total: const AsyncData<int>(9000000),
        ),
      );

      expect(find.text('BCS'), findsOneWidget);
      expect(find.text('2h 30m'), findsOneWidget);
    });

    testWidgets('a loading total shows a dash, never a fake zero', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(PlanTotalHeader(plan: plan), total: const AsyncLoading<int>()),
      );

      expect(find.text('0m'), findsNothing);
      expect(find.text('–'), findsOneWidget);
    });

    testWidgets('draws the seven-day sparkline in the plan color', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          PlanTotalHeader(plan: plan),
          sparkline: const AsyncData<List<SparklinePoint>>(week),
        ),
      );

      final StudySparkline sparkline = tester.widget<StudySparkline>(
        find.byType(StudySparkline),
      );
      expect(sparkline.points, week);
      expect(sparkline.color, Color(plan.color));
      expect(
        tester.getSize(find.byKey(const Key('plan_total_sparkline'))).height,
        kSparklineMinHeight,
      );
    });

    testWidgets('reserves the sparkline area while it loads', (tester) async {
      await tester.pumpWidget(
        _wrap(
          PlanTotalHeader(plan: plan),
          sparkline: const AsyncLoading<List<SparklinePoint>>(),
        ),
      );

      expect(find.byKey(const Key('plan_total_sparkline')), findsOneWidget);
      expect(find.byType(StudySparkline), findsNothing);
    });

    testWidgets('shows the plan color dot', (tester) async {
      await tester.pumpWidget(_wrap(PlanTotalHeader(plan: plan)));

      final dot = tester.widget<Container>(
        find.byKey(const Key('plan_header_color_dot')),
      );
      final decoration = dot.decoration! as BoxDecoration;
      expect(decoration.color, Color(plan.color));
    });
  });
}

/// Wraps the header with forced totals and sparkline values.
Widget _wrap(
  Widget child, {
  double textScale = 1,
  AsyncValue<int> total = const AsyncData<int>(0),
  AsyncValue<List<SparklinePoint>> sparkline =
      const AsyncData<List<SparklinePoint>>(<SparklinePoint>[]),
}) => ProviderScope(
  overrides: [
    planTotalMsProvider.overrideWith((ref, id) => total),
    planSparklineProvider.overrideWith((ref, id) => sparkline),
  ],
  child: MaterialApp(
    theme: lightTheme,
    builder: (context, appChild) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: appChild!,
    ),
    home: Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: child,
        ),
      ),
    ),
  ),
);
