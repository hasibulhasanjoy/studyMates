import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';

import 'helpers/pump_plans_app.dart';

/// T-10 step 9: moving a subject to another plan from Subject Detail.
void main() {
  group('T-10 step 9: move subject', () {
    Color dotColor(WidgetTester tester) {
      final container = tester.widget<Container>(
        find.byKey(const Key('subject_detail_color_dot')),
      );
      final decoration = container.decoration! as BoxDecoration;
      return decoration.color!;
    }

    Future<void> openSubjectMenu(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('subject_overflow_menu')));
      await tester.pumpAndSettle();
    }

    /// Opens the move sheet from the overflow menu.
    Future<void> openMoveSheet(WidgetTester tester) async {
      await openSubjectMenu(tester);
      await tester.tap(find.text('Move to another plan'));
      // The helper awaits the plan lookup before showing the sheet, so settle
      // the route animation first, then let the async gap fill in.
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
    }

    Future<void> insertSession(
      PlansAppHarness harness, {
      required String planId,
      required String subjectId,
      required String id,
    }) async {
      const now = 100000;
      await harness.db
          .into(harness.db.sessions)
          .insert(
            SessionsCompanion.insert(
              id: id,
              planId: planId,
              subjectId: Value(subjectId),
              startedAt: now,
              status: SessionStatus.completed,
              source: SessionSource.timer,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }

    Future<String?> sessionPlanId(
      PlansAppHarness harness, {
      required String sessionId,
    }) async {
      final row = await (harness.db.select(
        harness.db.sessions,
      )..where((s) => s.id.equals(sessionId))).getSingleOrNull();
      return row?.planId;
    }

    /// One-shot read of the subject ids in [planId], straight from the database.
    ///
    /// Drift watch streams cannot be awaited inside a widget test (the test zone
    /// blocks the event loop), so assertions read the rows directly.
    Future<List<String>> subjectIdsInPlan(
      PlansAppHarness harness,
      String planId,
    ) async {
      final rows = await (harness.db.select(
        harness.db.subjects,
      )..where((s) => s.planId.equals(planId))).get();
      return rows.map((row) => row.id).toList();
    }

    testWidgets('the sheet excludes the current plan and archived plans', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await harness.createPlan('IELTS');
      final archived = await harness.createPlan('Archived Plan');
      await harness.planRepository.setPlanArchived(archived.id, archived: true);

      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );
      await openMoveSheet(tester);

      expect(
        find.byKey(const Key('move_subject_sheet_surface')),
        findsOneWidget,
      );
      expect(find.byKey(Key('move_plan_option_${bcs.id}')), findsNothing);
      expect(find.byKey(Key('move_plan_option_${archived.id}')), findsNothing);
      expect(find.text('IELTS'), findsOneWidget);

      await unmountPlansApp(tester);
    });

    testWidgets('with no other plans the sheet shows a short message', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      // General is the only plan, so a subject inside it has nowhere to move.
      final general = await harness.generalPlan();
      final subject = await harness.createSubject(
        planId: general.id,
        name: 'English',
      );

      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(general.id, subject.id),
      );
      await openMoveSheet(tester);

      expect(find.text('No other plans to move to.'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('move_subject_sheet_scroll')),
          matching: find.byType(ListTile),
        ),
        findsNothing,
      );

      await unmountPlansApp(tester);
    });

    testWidgets(
      'successful move updates the breadcrumb and the old plan stream',
      (tester) async {
        final harness = await pumpPlansApp(tester);
        final bcs = await harness.createPlan('BCS');
        final english = await harness.createSubject(
          planId: bcs.id,
          name: 'English',
        );
        final ielts = await harness.createPlan('IELTS');

        await harness.pumpAt(
          tester,
          AppRoutes.subjectDetailPath(bcs.id, english.id),
        );
        expect(find.text('BCS › English'), findsOneWidget);

        await openMoveSheet(tester);
        await tester.tap(find.byKey(Key('move_plan_option_${ielts.id}')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('move_subject_confirm_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('move_subject_sheet_surface')),
          findsNothing,
        );
        expect(find.text('IELTS › English'), findsOneWidget);

        expect(await subjectIdsInPlan(harness, bcs.id), isEmpty);

        final stored = await harness.subjectRepository.getSubject(english.id);
        expect(stored!.planId, ielts.id);

        await unmountPlansApp(tester);
      },
    );

    testWidgets('moving a subject with a session updates the session plan_id', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      final ielts = await harness.createPlan('IELTS');
      await insertSession(
        harness,
        planId: bcs.id,
        subjectId: english.id,
        id: 'session-move',
      );

      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );
      await openMoveSheet(tester);
      await tester.tap(find.byKey(Key('move_plan_option_${ielts.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('move_subject_confirm_button')));
      await tester.pumpAndSettle();

      final stored = await harness.subjectRepository.getSubject(english.id);
      expect(stored!.planId, ielts.id);
      expect(await sessionPlanId(harness, sessionId: 'session-move'), ielts.id);

      await unmountPlansApp(tester);
    });

    testWidgets(
      'a name conflict in the target plan shows the error and changes '
      'nothing',
      (tester) async {
        final harness = await pumpPlansApp(tester);
        final bcs = await harness.createPlan('BCS');
        final english = await harness.createSubject(
          planId: bcs.id,
          name: 'English',
        );
        final ielts = await harness.createPlan('IELTS');
        await harness.createSubject(planId: ielts.id, name: 'english');
        await insertSession(
          harness,
          planId: bcs.id,
          subjectId: english.id,
          id: 'session-conflict',
        );

        await harness.pumpAt(
          tester,
          AppRoutes.subjectDetailPath(bcs.id, english.id),
        );
        await openMoveSheet(tester);
        await tester.tap(find.byKey(Key('move_plan_option_${ielts.id}')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('move_subject_confirm_button')));
        await tester.pumpAndSettle();

        expect(find.text('This name already exists.'), findsOneWidget);
        expect(
          find.byKey(const Key('move_subject_confirm_button')),
          findsOneWidget,
        );

        final stored = await harness.subjectRepository.getSubject(english.id);
        expect(stored!.planId, bcs.id);
        expect(await subjectIdsInPlan(harness, bcs.id), hasLength(1));
        // The session stays in the old plan too: a conflict changes nothing.
        expect(
          await sessionPlanId(harness, sessionId: 'session-conflict'),
          bcs.id,
        );

        await unmountPlansApp(tester);
      },
    );

    testWidgets('an override color stays put after the move, while an '
        'inherited color follows the new plan', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final inherited = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      final overridden = await harness.createSubject(
        planId: bcs.id,
        name: 'Math',
        color: 0xFFF2705E,
      );
      final ielts = await harness.createPlan('IELTS');

      // Move the inherited subject first.
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, inherited.id),
      );
      expect(dotColor(tester), Color(subjectDisplayColor(bcs.color, null)));
      await openMoveSheet(tester);
      await tester.tap(find.byKey(Key('move_plan_option_${ielts.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('move_subject_confirm_button')));
      await tester.pumpAndSettle();

      expect(dotColor(tester), Color(subjectDisplayColor(ielts.color, null)));

      // Now the overridden subject.
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, overridden.id),
      );
      expect(dotColor(tester), const Color(0xFFF2705E));
      await openMoveSheet(tester);
      await tester.tap(find.byKey(Key('move_plan_option_${ielts.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('move_subject_confirm_button')));
      await tester.pumpAndSettle();

      expect(dotColor(tester), const Color(0xFFF2705E));

      await unmountPlansApp(tester);
    });
  });
}
