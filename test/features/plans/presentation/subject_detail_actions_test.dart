import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';
import 'package:studymates/features/plans/presentation/plan_detail_screen.dart';
import 'package:studymates/features/plans/presentation/subject_detail_screen.dart';

import 'helpers/pump_plans_app.dart';

/// T-10 step 8: the Subject Detail actions (edit, archive, delete).
void main() {
  group('T-10 step 8: SubjectDetailScreen actions', () {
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

    Future<void> insertSession(
      PlansAppHarness harness, {
      required String planId,
      required String subjectId,
    }) async {
      const now = 100000;
      await harness.db
          .into(harness.db.sessions)
          .insert(
            SessionsCompanion.insert(
              id: 'session-$subjectId',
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

    testWidgets('renaming the subject updates the app bar title live', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );

      await tester.tap(find.byKey(const Key('subject_edit_action')));
      await tester.pumpAndSettle();
      expect(find.text('Edit subject'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('name_field')),
        'English Literature',
      );
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('English Literature'),
        ),
        findsOneWidget,
      );

      await unmountPlansApp(tester);
    });

    testWidgets('renaming to a name already used in the same plan is rejected '
        'inline', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.createSubject(planId: bcs.id, name: 'English');
      final math = await harness.createSubject(planId: bcs.id, name: 'Math');
      await harness.pumpAt(tester, AppRoutes.subjectDetailPath(bcs.id, math.id));

      await tester.tap(find.byKey(const Key('subject_edit_action')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('name_field')), 'english');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.text('This name already exists.'), findsOneWidget);
      expect(find.byKey(const Key('edit_sheet_scroll')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Math'),
        ),
        findsOneWidget,
      );

      await unmountPlansApp(tester);
    });

    testWidgets('renaming to a name used only in another plan succeeds', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.createSubject(planId: bcs.id, name: 'English');
      final ielts = await harness.createPlan('IELTS');
      final math = await harness.createSubject(planId: ielts.id, name: 'Math');
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(ielts.id, math.id),
      );

      await tester.tap(find.byKey(const Key('subject_edit_action')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('name_field')), 'English');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sheet_scroll')), findsNothing);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('English'),
        ),
        findsOneWidget,
      );
      final stored = await harness.subjectRepository.getSubject(math.id);
      expect(stored!.name, 'English');
      expect(stored.planId, ielts.id);

      await unmountPlansApp(tester);
    });

    testWidgets('setting a color override changes the dot and Use plan color '
        'restores the inherited color', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );
      expect(dotColor(tester), Color(subjectDisplayColor(bcs.color, null)));

      await tester.tap(find.byKey(const Key('subject_edit_action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('color_swatch_Coral')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(dotColor(tester), kSubjectCoral);

      await tester.tap(find.byKey(const Key('subject_edit_action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('use_plan_color_chip')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(dotColor(tester), Color(subjectDisplayColor(bcs.color, null)));

      await unmountPlansApp(tester);
    });

    testWidgets('Archive then Unarchive toggles the menu item and the header '
        'label', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );

      await openSubjectMenu(tester);
      expect(find.text('Archive'), findsOneWidget);
      await tester.tap(find.text('Archive'));
      await tester.pumpAndSettle();
      expect(find.text('Archived'), findsOneWidget);

      await openSubjectMenu(tester);
      expect(find.text('Unarchive'), findsOneWidget);
      await tester.tap(find.text('Unarchive'));
      await tester.pumpAndSettle();
      expect(find.text('Archived'), findsNothing);

      await unmountPlansApp(tester);
    });

    testWidgets('deleting an empty subject pops back to Plan Detail and '
        'removes it', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );

      await openSubjectMenu(tester);
      await tester.tap(find.text('Delete subject'));
      await tester.pumpAndSettle();
      expect(find.text('Delete?'), findsOneWidget);
      expect(await harness.subjectRepository.getSubject(english.id), isNotNull);

      await tester.tap(find.byKey(const Key('confirm_delete_button')));
      await tester.pumpAndSettle();

      expect(find.byType(SubjectDetailScreen), findsNothing);
      expect(find.byType(PlanDetailScreen), findsOneWidget);
      expect(await harness.subjectRepository.getSubject(english.id), isNull);

      await unmountPlansApp(tester);
    });

    testWidgets('deleting a subject with a session is blocked with the study '
        'logs message', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await insertSession(harness, planId: bcs.id, subjectId: english.id);
      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );

      await openSubjectMenu(tester);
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
      expect(find.text('Archive instead'), findsOneWidget);
      expect(find.byType(SubjectDetailScreen), findsOneWidget);
      expect(await harness.subjectRepository.getSubject(english.id), isNotNull);

      await unmountPlansApp(tester);
    });
  });
}