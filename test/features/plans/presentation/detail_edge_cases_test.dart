import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/router/app_router.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/presentation/library_screen.dart';
import 'package:studymates/features/plans/presentation/plan_detail_screen.dart';
import 'package:studymates/features/plans/presentation/providers/plan_detail_providers.dart';
import 'package:studymates/features/plans/presentation/subject_detail_screen.dart';
import 'package:studymates/main.dart';

import '../../../core/db/db_test_utils.dart';
import '../../../support/onboarding_test_support.dart';
import 'helpers/pump_plans_app.dart';

void main() {
  group('T-10 step 10: edge cases', () {
    testWidgets('plan deleted while open pops back safely', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));
      expect(find.byType(PlanDetailScreen), findsOneWidget);

      await harness.planRepository.deletePlan(bcs.id);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(PlanDetailScreen), findsNothing);
      await unmountPlansApp(tester);
    });

    testWidgets('subject deleted while open pops back safely', (tester) async {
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
      expect(find.byType(SubjectDetailScreen), findsOneWidget);

      await harness.subjectRepository.deleteSubject(english.id);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SubjectDetailScreen), findsNothing);
      await unmountPlansApp(tester);
    });

    testWidgets('unknown plan id shows not found state with back button', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);

      await harness.pumpAt(tester, AppRoutes.planDetailPath('unknown-plan-id'));

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('plan_detail_not_found')), findsOneWidget);
      expect(find.text('Plan not found.'), findsOneWidget);
      expect(find.byKey(const Key('plan_not_found_back')), findsOneWidget);

      await tester.tap(find.byKey(const Key('plan_not_found_back')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(PlanDetailScreen), findsNothing);
      await unmountPlansApp(tester);
    });

    testWidgets('unknown subject id shows not found state with back button', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final general = await harness.generalPlan();

      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(general.id, 'unknown-subject-id'),
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('subject_detail_not_found')), findsOneWidget);
      expect(find.text('Subject not found.'), findsOneWidget);
      expect(find.byKey(const Key('detail_not_found_back')), findsOneWidget);

      await tester.tap(find.byKey(const Key('detail_not_found_back')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SubjectDetailScreen), findsNothing);
      await unmountPlansApp(tester);
    });

    testWidgets('malformed ids do not throw and show not found state', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);

      await harness.pumpAt(tester, '/library/plan/%20/subject/@@@');

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('subject_detail_not_found')), findsOneWidget);
      expect(find.byKey(const Key('detail_not_found_back')), findsOneWidget);
      await unmountPlansApp(tester);
    });

    testWidgets(
      'archived plan opened from Library archived toggle works and offers Unarchive',
      (tester) async {
        final harness = await pumpPlansApp(tester);
        final bcs = await harness.createPlan('BCS');
        await harness.planRepository.setPlanArchived(bcs.id, archived: true);

        await harness.pumpAt(tester, AppRoutes.library);
        expect(find.byType(LibraryScreen), findsOneWidget);
        expect(find.text('BCS'), findsNothing);

        await tester.tap(find.byKey(const Key('show_archived_toggle')));
        await tester.pumpAndSettle();
        expect(find.text('BCS'), findsOneWidget);

        await tester.tap(find.text('BCS'));
        await tester.pumpAndSettle();

        expect(find.byType(PlanDetailScreen), findsOneWidget);
        expect(
          find.byKey(const Key('plan_show_archived_toggle')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('plan_overflow_menu')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('plan_archive_menu_item')), findsOneWidget);
        expect(find.text('Unarchive'), findsOneWidget);
        expect(find.text('Archive'), findsNothing);
        await unmountPlansApp(tester);
      },
    );

    testWidgets('archiving a plan leaves its subjects attached and untouched', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      final math = await harness.createSubject(planId: bcs.id, name: 'Math');

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      await tester.tap(find.byKey(const Key('plan_overflow_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('plan_archive_menu_item')));
      await tester.pumpAndSettle();

      final plan = await harness.planRepository.getPlan(bcs.id);
      expect(plan?.isArchived, isTrue);

      final subjectRows = await harness.db.select(harness.db.subjects).get();
      final subjects = subjectRows.where((s) => s.planId == bcs.id).toList();
      expect(subjects.map((s) => s.id).toSet(), {english.id, math.id});
      expect(subjects.every((s) => s.planId == bcs.id), isTrue);
      expect(subjects.every((s) => !s.isArchived), isTrue);
      expect(subjects.map((s) => s.name).toSet(), {'English', 'Math'});
      await unmountPlansApp(tester);
    });

    testWidgets(
      'plan detail has no overflow at text scale 1.3 with Bangla name',
      (tester) async {
        final harness = await pumpPlansApp(tester);
        final plan = await harness.createPlan('বাংলা পরিকল্পনা বিষয়');
        await harness.createSubject(
          planId: plan.id,
          name: 'বাংলা সাহিত্য ও ব্যাকরণ বিষয়',
        );

        tester.view.physicalSize = const Size(800, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await harness.pumpAt(tester, AppRoutes.planDetailPath(plan.id));
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: UncontrolledProviderScope(
              container: harness.container,
              child: MaterialApp.router(
                routerConfig: harness.container.read(routerProvider),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await unmountPlansApp(tester);
      },
    );

    testWidgets(
      'subject detail has no overflow at text scale 1.3 with Bangla name',
      (tester) async {
        final harness = await pumpPlansApp(tester);
        final plan = await harness.createPlan('বাংলা পরিকল্পনা');
        final subject = await harness.createSubject(
          planId: plan.id,
          name: 'বাংলা সাহিত্য ও ব্যাকরণ বিষয়',
        );

        tester.view.physicalSize = const Size(800, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await harness.pumpAt(
          tester,
          AppRoutes.subjectDetailPath(plan.id, subject.id),
        );
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: UncontrolledProviderScope(
              container: harness.container,
              child: MaterialApp.router(
                routerConfig: harness.container.read(routerProvider),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await unmountPlansApp(tester);
      },
    );

    testWidgets('tap targets are at least 48dp on plan and subject detail', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));
      expect(
        tester.getSize(find.byKey(const Key('plan_edit_action'))).width,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getSize(find.byKey(const Key('plan_edit_action'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getSize(find.byKey(const Key('plan_overflow_menu'))).width,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester
            .getSize(find.byKey(const Key('plan_show_archived_toggle')))
            .width,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester
            .getSize(find.byKey(ValueKey('subject_tile_${english.id}')))
            .height,
        greaterThanOrEqualTo(48),
      );

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('subject_edit_action'))).width,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getSize(find.byKey(const Key('subject_edit_action'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getSize(find.byKey(const Key('subject_overflow_menu'))).width,
        greaterThanOrEqualTo(48),
      );
      await unmountPlansApp(tester);
    });

    group('loading and error states', () {
      testWidgets(
        'plan detail renders loading and error states without exceptions',
        (tester) async {
          final db = openMemoryDb();
          await db.select(db.plans).get();
          await markOnboardingDone(db);
          addTearDown(db.close);

          final loadingController = StreamController<Plan?>();
          addTearDown(loadingController.close);

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                planByIdProvider('p1')
                    .overrideWith((ref) => loadingController.stream),
                subjectsOfPlanProvider('p1')
                    .overrideWith((ref) => Stream.value(const <Subject>[])),
              ],
              child: const StudyMatesApp(),
            ),
          );
          await tester.pump();
          final container = ProviderScope.containerOf(
            tester.element(find.byType(StudyMatesApp)),
          );
          container.read(routerProvider).go(AppRoutes.planDetailPath('p1'));
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('plan_detail_loading')), findsOneWidget);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 1));
          await tester.pump(const Duration(milliseconds: 1));

          final errorController = StreamController<Plan?>();
          addTearDown(errorController.close);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                planByIdProvider('p1')
                    .overrideWith((ref) => errorController.stream),
                subjectsOfPlanProvider('p1')
                    .overrideWith((ref) => Stream.value(const <Subject>[])),
              ],
              child: const StudyMatesApp(),
            ),
          );
          await tester.pump();
          final c2 = ProviderScope.containerOf(
            tester.element(find.byType(StudyMatesApp)),
          );
          c2.read(routerProvider).go(AppRoutes.planDetailPath('p1'));
          await tester.pump();
          errorController.addError(StateError('boom'));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('plan_detail_error')), findsOneWidget);
          expect(find.text('boom'), findsNothing);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 1));
          await tester.pump(const Duration(milliseconds: 1));
        },
      );

      testWidgets(
        'subject detail renders loading and error states without exceptions',
        (tester) async {
          final db = openMemoryDb();
          await db.select(db.plans).get();
          await markOnboardingDone(db);
          addTearDown(db.close);

          final loadingController = StreamController<Subject?>();
          addTearDown(loadingController.close);

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                subjectByIdProvider('s1')
                    .overrideWith((ref) => loadingController.stream),
              ],
              child: const StudyMatesApp(),
            ),
          );
          await tester.pump();
          final container = ProviderScope.containerOf(
            tester.element(find.byType(StudyMatesApp)),
          );
          container
              .read(routerProvider)
              .go(AppRoutes.subjectDetailPath('p1', 's1'));
          await tester.pump();

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const Key('subject_detail_loading')),
            findsOneWidget,
          );

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 1));
          await tester.pump(const Duration(milliseconds: 1));

          final errorController = StreamController<Subject?>();
          addTearDown(errorController.close);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                appDatabaseProvider.overrideWithValue(db),
                subjectByIdProvider('s1')
                    .overrideWith((ref) => errorController.stream),
              ],
              child: const StudyMatesApp(),
            ),
          );
          await tester.pump();
          final c2 = ProviderScope.containerOf(
            tester.element(find.byType(StudyMatesApp)),
          );
          c2.read(routerProvider).go(AppRoutes.subjectDetailPath('p1', 's1'));
          await tester.pump();
          errorController.addError(StateError('boom'));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('subject_detail_error')), findsOneWidget);
          expect(find.text('boom'), findsNothing);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 1));
          await tester.pump(const Duration(milliseconds: 1));
        },
      );
    });
  });
}
