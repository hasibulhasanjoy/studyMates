import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/features/plans/presentation/library_screen.dart';
import 'package:studymates/features/plans/presentation/plan_detail_screen.dart';
import 'package:studymates/features/plans/presentation/widgets/plan_total_header.dart';

import 'helpers/pump_plans_app.dart';

/// T-10 step 6: the Plan Detail actions (add subject, edit, archive, delete).
void main() {
  group('T-10 step 6: PlanDetailScreen actions', () {
    Future<void> openPlanMenu(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('plan_overflow_menu')));
      await tester.pumpAndSettle();
    }

    Future<void> insertSession(
      PlansAppHarness harness, {
      required String planId,
    }) async {
      const now = 100000;
      await harness.db
          .into(harness.db.sessions)
          .insert(
            SessionsCompanion.insert(
              id: 'session-$planId',
              planId: planId,
              startedAt: now,
              status: SessionStatus.completed,
              source: SessionSource.timer,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }

    testWidgets('the FAB opens the sheet with this plan locked, and saving '
        'English adds it to the list', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      await tester.tap(find.byKey(const Key('add_subject_fab')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('edit_sheet_surface')),
          matching: find.text('Add subject'),
        ),
        findsOneWidget,
      );
      final dropdown = tester.widget<DropdownButtonFormField<String>>(
        find.byKey(const Key('parent_plan_dropdown')),
      );
      expect(dropdown.onChanged, isNull);
      expect(
        find.descendant(
          of: find.byKey(const Key('parent_plan_dropdown')),
          matching: find.text('BCS'),
        ),
        findsOneWidget,
      );

      await tester.enterText(find.byKey(const Key('name_field')), 'English');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sheet_scroll')), findsNothing);
      expect(find.text('English'), findsOneWidget);
      final subjects = await harness.db.select(harness.db.subjects).get();
      expect(subjects.single.name, 'English');
      expect(subjects.single.planId, bcs.id);

      await unmountPlansApp(tester);
    });

    testWidgets('adding a lowercase duplicate shows the name-taken error '
        'inline', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.createSubject(planId: bcs.id, name: 'English');
      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      await tester.tap(find.byKey(const Key('add_subject_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('name_field')), 'english');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.text('This name already exists.'), findsOneWidget);
      expect(find.byKey(const Key('edit_sheet_scroll')), findsOneWidget);

      await unmountPlansApp(tester);
    });

    testWidgets('renaming the plan updates the app bar title live', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      await tester.tap(find.byKey(const Key('plan_edit_action')));
      await tester.pumpAndSettle();
      expect(find.text('Edit plan'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('name_field')),
        'BCS Updated',
      );
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('BCS Updated'),
        ),
        findsOneWidget,
      );

      await unmountPlansApp(tester);
    });

    testWidgets('Archive then Unarchive toggles the menu item, the header '
        'label and the FAB', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));
      expect(find.byKey(const Key('add_subject_fab')), findsOneWidget);

      await openPlanMenu(tester);
      expect(find.text('Archive'), findsOneWidget);
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(PlanTotalHeader),
          matching: find.text('Archived'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('add_subject_fab')), findsNothing);

      await openPlanMenu(tester);
      expect(find.text('Unarchive'), findsOneWidget);
      await tester.tap(find.text('Unarchive'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(PlanTotalHeader),
          matching: find.text('Archived'),
        ),
        findsNothing,
      );
      expect(find.byKey(const Key('add_subject_fab')), findsOneWidget);

      await unmountPlansApp(tester);
    });

    testWidgets('General offers no Archive or Delete but can be renamed', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final general = await harness.generalPlan();
      await harness.pumpAt(tester, AppRoutes.planDetailPath(general.id));

      expect(find.byKey(const Key('plan_overflow_menu')), findsNothing);
      expect(find.text('Archive'), findsNothing);
      expect(find.text('Delete plan'), findsNothing);

      await tester.tap(find.byKey(const Key('plan_edit_action')));
      await tester.pumpAndSettle();
      expect(find.text('Edit plan'), findsOneWidget);

      await unmountPlansApp(tester);
    });

    testWidgets('deleting an empty plan pops back to the Library and removes '
        'it', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      await openPlanMenu(tester);
      await tester.tap(find.text('Delete plan'));
      await tester.pumpAndSettle();
      expect(find.text('Delete?'), findsOneWidget);
      expect(await harness.planRepository.getPlan(bcs.id), isNotNull);

      await tester.tap(find.byKey(const Key('confirm_delete_button')));
      await tester.pumpAndSettle();

      expect(find.byType(PlanDetailScreen), findsNothing);
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(await harness.planRepository.getPlan(bcs.id), isNull);

      await unmountPlansApp(tester);
    });

    testWidgets('deleting a plan with a session is blocked with the study logs '
        'message', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await insertSession(harness, planId: bcs.id);
      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      await openPlanMenu(tester);
      await tester.tap(find.text('Delete plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_delete_button')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('This has study logs. Archive it instead.'),
        ),
        findsOneWidget,
      );
      expect(find.text('Archive instead'), findsOneWidget);
      expect(find.byType(PlanDetailScreen), findsOneWidget);
      expect(await harness.planRepository.getPlan(bcs.id), isNotNull);

      await unmountPlansApp(tester);
    });

    testWidgets('an archived plan has no FAB', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.planRepository.setPlanArchived(bcs.id, archived: true);
      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      expect(find.byKey(const Key('add_subject_fab')), findsNothing);
      expect(find.byKey(const Key('empty_add_subject_button')), findsNothing);

      await unmountPlansApp(tester);
    });
  });
}
