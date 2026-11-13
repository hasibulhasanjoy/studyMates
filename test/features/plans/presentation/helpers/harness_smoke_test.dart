import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/router/app_routes.dart';

import 'pump_plans_app.dart';

/// T-10 step 3: smoke test for the shared plans-app harness.
void main() {
  group('T-10 step 3: plans app harness', () {
    testWidgets('pumps the Library route and finds the General plan card', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester, route: AppRoutes.library);

      expect(find.text('Library'), findsOneWidget);

      final general = await harness.generalPlan();
      expect(
        find.byKey(ValueKey('plan_card_${general.id}')),
        findsOneWidget,
      );
      expect(find.text('General'), findsOneWidget);

      await unmountPlansApp(tester);
    });

    testWidgets('seeding BCS and English through the repositories works', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester, route: AppRoutes.library);

      final bcs = await harness.createPlan('BCS');
      await harness.createSubject(planId: bcs.id, name: 'English');
      await tester.pumpAndSettle();

      final card = find.byKey(ValueKey('plan_card_${bcs.id}'));
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('BCS')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('1 subject')),
        findsOneWidget,
      );

      await unmountPlansApp(tester);
    });
  });
}
