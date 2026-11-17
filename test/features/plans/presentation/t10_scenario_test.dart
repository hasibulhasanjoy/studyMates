import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/features/plans/presentation/library_screen.dart';
import 'package:studymates/features/plans/presentation/plan_detail_screen.dart';
import 'package:studymates/features/plans/presentation/subject_detail_screen.dart';

import 'helpers/pump_plans_app.dart';

/// Closes the "Move to another plan" sheet if it is still mounted.
/// A leftover modal barrier absorbs pointer events and makes later taps
/// (e.g. on the AppBar edit action) miss their target.
Future<void> dismissMoveSheetIfOpen(WidgetTester tester) async {
  final sheet = find.byKey(const Key('move_subject_sheet_surface'));
  if (sheet.evaluate().isEmpty) return;
  Navigator.of(tester.element(sheet)).pop();
  await tester.pumpAndSettle();
}

void main() {
  // Make any tap that misses its target fail immediately at the real cause,
  // instead of surfacing one step later as "Bad state: No element".
  setUp(() {
    WidgetController.hitTestWarningShouldBeFatal = true;
  });

  group('T-10 step 11: end-to-end scenario', () {
    testWidgets('full Library to Plan Detail to Subject Detail scenario', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);

      await harness.pumpAt(tester, AppRoutes.library);
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect(find.text('General'), findsOneWidget);

      final bcs = await harness.createPlan('BCS');
      await tester.pumpAndSettle();

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));
      await tester.pumpAndSettle();
      expect(find.byType(PlanDetailScreen), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('BCS')),
        findsOneWidget,
      );

      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await tester.pumpAndSettle();
      expect(find.text('English'), findsOneWidget);

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.byType(SubjectDetailScreen), findsOneWidget);
      expect(find.text('BCS › English'), findsOneWidget);

      // Rename English -> English Lit
      await tester.tap(find.byKey(const Key('subject_edit_action')));
      await tester.pumpAndSettle();
      expect(find.text('Edit subject'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('name_field')),
        'English Lit',
      );
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();
      expect(find.text('BCS › English Lit'), findsOneWidget);

      // Rename back
      await tester.tap(find.byKey(const Key('subject_edit_action')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('name_field')), 'English');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();
      expect(find.text('BCS › English'), findsOneWidget);

      // Archive / Unarchive
      await tester.tap(find.byKey(const Key('subject_overflow_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(find.text('Archived'), findsOneWidget);

      await tester.tap(find.byKey(const Key('subject_overflow_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unarchive'));
      await tester.pumpAndSettle();
      expect(find.text('Archived'), findsNothing);

      // Second plan with a same-named subject (to force a move conflict)
      final ielts = await harness.createPlan('IELTS');
      await tester.pumpAndSettle();
      await harness.pumpAt(tester, AppRoutes.planDetailPath(ielts.id));
      await tester.pumpAndSettle();
      final ieltsEnglish = await harness.createSubject(
        planId: ielts.id,
        name: 'English',
      );
      await tester.pumpAndSettle();
      expect(find.text('English'), findsOneWidget);

      // Move BCS English -> IELTS: must fail with a duplicate-name error
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );
      await tester.pumpAndSettle();
      expect(find.text('BCS › English'), findsOneWidget);

      await tester.tap(find.byKey(const Key('subject_overflow_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to another plan'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('move_subject_sheet_surface')),
        findsOneWidget,
      );
      expect(find.text('IELTS'), findsOneWidget);
      await tester.tap(find.byKey(Key('move_plan_option_${ielts.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('move_subject_confirm_button')));
      await tester.pumpAndSettle();

      expect(find.text('This name already exists.'), findsOneWidget);
      expect(
        find.byKey(const Key('move_subject_confirm_button')),
        findsOneWidget,
      );
      final stillInBcs = await harness.subjectRepository.getSubject(english.id);
      expect(stillInBcs!.planId, bcs.id);

      await tester.tap(find.byKey(const Key('move_subject_cancel')));
      await tester.pumpAndSettle();

      // FIX 1: the sheet must not stay mounted when we navigate away.
      // If Cancel is meant to only clear the error (sheet stays open),
      // this closes it explicitly. If Cancel is meant to close the sheet,
      // this is a no-op and you can replace it with:
      //   expect(find.byKey(const Key('move_subject_sheet_surface')),
      //       findsNothing);
      await dismissMoveSheetIfOpen(tester);
      expect(find.byKey(const Key('move_subject_sheet_surface')), findsNothing);

      // Rename the IELTS subject so the later move can succeed
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(ielts.id, ieltsEnglish.id),
      );
      // FIX 2: let async data load so the edit action becomes enabled.
      await tester.pumpAndSettle();
      expect(find.text('IELTS › English'), findsOneWidget);

      await tester.tap(find.byKey(const Key('subject_edit_action')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('name_field')), 'Reading');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();
      expect(find.text('IELTS › Reading'), findsOneWidget);

      // Move BCS English -> IELTS again: now succeeds
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );
      await tester.pumpAndSettle();
      expect(find.text('BCS › English'), findsOneWidget);

      await tester.tap(find.byKey(const Key('subject_overflow_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to another plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('move_plan_option_${ielts.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('move_subject_confirm_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('move_subject_sheet_surface')), findsNothing);
      expect(find.text('IELTS › English'), findsOneWidget);
      final moved = await harness.subjectRepository.getSubject(english.id);
      expect(moved!.planId, ielts.id);

      // General plan has no archive/delete actions
      final general = await harness.generalPlan();
      await harness.pumpAt(tester, AppRoutes.planDetailPath(general.id));
      await tester.pumpAndSettle();
      expect(find.byType(PlanDetailScreen), findsOneWidget);
      expect(find.byKey(const Key('plan_overflow_menu')), findsNothing);
      expect(find.text('Archive'), findsNothing);
      expect(find.text('Delete plan'), findsNothing);

      // Add a study log so delete must be blocked
      const now = 100000;
      await harness.db
          .into(harness.db.sessions)
          .insert(
            SessionsCompanion.insert(
              id: 'session-scenario',
              planId: ielts.id,
              subjectId: Value(english.id),
              startedAt: now,
              status: SessionStatus.completed,
              source: SessionSource.timer,
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Delete subject with logs -> blocked, offer archive
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(ielts.id, english.id),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SubjectDetailScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('subject_overflow_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete subject'));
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
      expect(await harness.subjectRepository.getSubject(english.id), isNotNull);
      await tester.tap(find.byKey(const Key('archive_instead_button')));
      await tester.pumpAndSettle();

      // Delete plan with logs -> blocked, offer archive
      await harness.pumpAt(tester, AppRoutes.planDetailPath(ielts.id));
      await tester.pumpAndSettle();
      expect(find.byType(PlanDetailScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('plan_overflow_menu')));
      await tester.pumpAndSettle();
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
      expect(await harness.planRepository.getPlan(ielts.id), isNotNull);
      await tester.tap(find.byKey(const Key('archive_instead_button')));
      await tester.pumpAndSettle();

      await unmountPlansApp(tester);
    });
  });
}
