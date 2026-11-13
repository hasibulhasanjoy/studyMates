import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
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

    testWidgets('shows the plan name and the placeholder 0m total', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(PlanTotalHeader(plan: plan)));

      expect(find.text('BCS'), findsOneWidget);
      expect(find.text('0m'), findsOneWidget);
    });

    testWidgets('reserves an empty sparkline area', (tester) async {
      await tester.pumpWidget(_wrap(PlanTotalHeader(plan: plan)));

      expect(find.byKey(const Key('plan_total_sparkline')), findsOneWidget);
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

/// Wraps a widget in the app theme with realistic width constraints.
Widget _wrap(Widget child, {double textScale = 1}) => MaterialApp(
  theme: lightTheme,
  builder: (context, appChild) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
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
);