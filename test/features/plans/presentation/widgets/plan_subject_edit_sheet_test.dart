import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/converters.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/plan_repository.dart';
import 'package:studymates/features/plans/domain/plan_with_subject_count.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/plans/presentation/widgets/plan_subject_edit_sheet.dart';

/// A [PlanRepository] that delays [renamePlan] until [gate] completes, so a
/// test can observe the sheet's in-flight "saving" state.
class _GatedPlanRepository implements PlanRepository {
  _GatedPlanRepository(this._inner, this._gate);

  final PlanRepository _inner;
  final Completer<void> _gate;

  @override
  Stream<List<Plan>> watchPlans({bool includeArchived = false}) =>
      _inner.watchPlans(includeArchived: includeArchived);

  @override
  Stream<List<PlanWithSubjectCount>> watchPlansWithSubjectCount() =>
      _inner.watchPlansWithSubjectCount();

  @override
  Stream<Plan?> watchPlan(String id) => _inner.watchPlan(id);

  @override
  Future<Plan?> getPlan(String id) => _inner.getPlan(id);

  @override
  Future<List<Plan>> listPlans({bool includeArchived = false}) =>
      _inner.listPlans(includeArchived: includeArchived);

  @override
  Future<Plan> createPlan({required String name, int? color, String? icon}) =>
      _inner.createPlan(name: name, color: color, icon: icon);

  @override
  Future<Plan> renamePlan(String id, String name) async {
    await _gate.future;
    return _inner.renamePlan(id, name);
  }

  @override
  Future<Plan> setPlanColor(String id, int color) =>
      _inner.setPlanColor(id, color);

  @override
  Future<Plan> setPlanArchived(String id, {required bool archived}) =>
      _inner.setPlanArchived(id, archived: archived);

  @override
  Future<void> deletePlan(String id) => _inner.deletePlan(id);
}

/// Pumps a host screen with a button that opens the sheet and captures the
/// value the helper returns.
class _Harness {
  _Harness(this.db);

  final AppDatabase db;
  Object? result;

  /// The repository backed by [db].
  PlanRepository get repo => buildPlanRepository(db);

  Future<Plan> createPlan(
    String name, {
    int? color,
    bool archived = false,
  }) async {
    final repo = buildPlanRepository(db);
    final plan = await repo.createPlan(name: name, color: color);
    if (archived) {
      await repo.setPlanArchived(plan.id, archived: true);
    }
    return repo.getPlan(plan.id).then((p) => p!);
  }

  /// The seeded default plan ("General"), read straight from the database.
  Future<Plan> defaultPlan() async {
    final row = await (db.select(
      db.plans,
    )..where((p) => p.isDefault.equals(true))).getSingle();
    return Plan(
      id: row.id,
      name: row.name,
      color: row.color,
      icon: row.icon,
      isArchived: row.isArchived,
      isDefault: row.isDefault,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  Future<Subject> createSubject(
    String planId,
    String name, {
    int? color,
    bool archived = false,
  }) async {
    final repo = buildSubjectRepository(db);
    final subject = await repo.createSubject(
      planId: planId,
      name: name,
      color: color,
    );
    if (archived) {
      await repo.setSubjectArchived(subject.id, archived: true);
    }
    return (await repo.getSubject(subject.id))!;
  }

  /// Adds a completed session so the entity counts as "has history".
  Future<void> addSession({required String planId, String? subjectId}) async {
    const now = 100000;
    await db
        .into(db.sessions)
        .insert(
          SessionsCompanion.insert(
            id: 'session-${planId.hashCode}-${subjectId ?? 'none'}',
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

  /// Pumps a screen whose button opens the sheet.
  ///
  /// [open] receives the sheet's `showPlanSubjectEditSheet` and returns the
  /// future its caller would await, so the result is captured.
  Future<void> pump(
    WidgetTester tester,
    Future<Object?> Function(BuildContext context) open, {
    double textScale = 1,
    PlanRepository? planRepository,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          if (planRepository != null)
            planRepositoryProvider.overrideWithValue(planRepository),
        ],
        child: MaterialApp(
          theme: _testTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await open(context);
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    // Let the helper's async plan lookup finish before the sheet is built.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
  }
}

ThemeData _testTheme() => lightTheme;

void main() {
  group('T-09 step 6: plan_subject_edit_sheet', () {
    late AppDatabase db;
    late _Harness harness;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      harness = _Harness(db);
      // Let the seed migration (default plan "General") run.
      await db.select(db.plans).get();
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets('create plan mode shows "Add plan" and no archive, delete '
        'or parent-plan controls', (tester) async {
      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null),
      );

      expect(find.text('Add plan'), findsOneWidget);
      expect(find.byKey(const Key('archive_button')), findsNothing);
      expect(find.byKey(const Key('overflow_menu')), findsNothing);
      expect(find.byKey(const Key('parent_plan_dropdown')), findsNothing);
      expect(find.byKey(const Key('use_plan_color_chip')), findsNothing);
    });

    testWidgets('empty name then Save shows the E_NAME_EMPTY message and '
        'keeps the sheet open', (tester) async {
      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null),
      );

      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.text('Enter a name of 1 to 40 characters.'), findsOneWidget);
      expect(find.byKey(const Key('edit_sheet_scroll')), findsOneWidget);
    });

    testWidgets('duplicate plan name in a different case shows E_NAME_TAKEN '
        'inline', (tester) async {
      await harness.createPlan('BCS');

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null),
      );
      await tester.enterText(find.byKey(const Key('name_field')), 'bcs');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.text('This name already exists.'), findsOneWidget);
      expect(find.byKey(const Key('edit_sheet_scroll')), findsOneWidget);
    });

    testWidgets('an archived plan name is still taken', (tester) async {
      await harness.createPlan('History', archived: true);

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null),
      );
      await tester.enterText(find.byKey(const Key('name_field')), 'History');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.text('This name already exists.'), findsOneWidget);
    });

    testWidgets('a valid name saves, closes the sheet and returns the new '
        'plan', (tester) async {
      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null),
      );

      await tester.enterText(find.byKey(const Key('name_field')), 'BCS');
      await tester.tap(find.byKey(const Key('color_swatch_Coral')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sheet_scroll')), findsNothing);

      final saved = harness.result;
      expect(saved, isA<Plan>());
      final plan = saved! as Plan;
      expect(plan.name, 'BCS');
      expect(plan.icon, 'book');
      expect(plan.color, kSubjectCoral.toARGB32());
      expect(plan.isDefault, isFalse);
    });

    testWidgets('edit plan mode is prefilled with the name and color and can '
        'rename', (tester) async {
      final plan = await harness.createPlan(
        'BCS',
        color: kSubjectTeal.toARGB32(),
      );

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null, plan: plan),
      );

      expect(find.text('Edit plan'), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const Key('name_field')),
      );
      expect(field.controller?.text, 'BCS');
      expect(find.byIcon(Icons.check), findsOneWidget);

      await tester.enterText(find.byKey(const Key('name_field')), 'BCS 2');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      final renamed = harness.result! as Plan;
      expect(renamed.id, plan.id);
      expect(renamed.name, 'BCS 2');
    });

    testWidgets('edit plan mode can change the color and Save persists it', (
      tester,
    ) async {
      final plan = await harness.createPlan(
        'BCS',
        color: kSubjectTeal.toARGB32(),
      );

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null, plan: plan),
      );

      await tester.tap(find.byKey(const Key('color_swatch_Coral')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sheet_scroll')), findsNothing);
      final saved = harness.result! as Plan;
      expect(saved.id, plan.id);
      expect(saved.color, kSubjectCoral.toARGB32());

      final stored = await buildPlanRepository(db).getPlan(plan.id);
      expect(stored!.color, kSubjectCoral.toARGB32());
    });

    testWidgets('General (the default plan) shows neither Archive nor Delete, '
        'and can still be renamed', (tester) async {
      final general = await harness.defaultPlan();

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null, plan: general),
      );

      expect(find.byKey(const Key('archive_button')), findsNothing);
      expect(find.byKey(const Key('overflow_menu')), findsNothing);

      await tester.enterText(find.byKey(const Key('name_field')), 'General 2');
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect((harness.result! as Plan).name, 'General 2');
    });

    testWidgets('Archive archives a normal plan and closes the sheet', (
      tester,
    ) async {
      final plan = await harness.createPlan('BCS');

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null, plan: plan),
      );

      expect(find.text('Archive'), findsOneWidget);
      await tester.tap(find.byKey(const Key('archive_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sheet_scroll')), findsNothing);
      final stored = await buildPlanRepository(db).getPlan(plan.id);
      expect(stored!.isArchived, isTrue);
      expect(harness.result, isNull);
    });

    testWidgets('an archived plan shows "Unarchive"', (tester) async {
      final plan = await harness.createPlan('Old', archived: true);

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null, plan: plan),
      );

      expect(find.text('Unarchive'), findsOneWidget);
      expect(find.text('Archive'), findsNothing);

      await tester.tap(find.byKey(const Key('archive_button')));
      await tester.pumpAndSettle();

      final stored = await buildPlanRepository(db).getPlan(plan.id);
      expect(stored!.isArchived, isFalse);
    });

    testWidgets('deleting a plan with no sessions asks for confirmation and '
        'removes it', (tester) async {
      final plan = await harness.createPlan('Temp');

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null, plan: plan),
      );

      await tester.tap(find.byKey(const Key('overflow_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      // The confirmation dialog is shown and the plan still exists.
      expect(find.text('Delete?'), findsOneWidget);
      expect(await buildPlanRepository(db).getPlan(plan.id), isNotNull);

      await tester.tap(find.byKey(const Key('confirm_delete_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sheet_scroll')), findsNothing);
      expect(await buildPlanRepository(db).getPlan(plan.id), isNull);
    });

    testWidgets('deleting a plan with a session offers Archive instead, which '
        'archives it', (tester) async {
      final plan = await harness.createPlan('With Logs');
      await harness.addSession(planId: plan.id);

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null, plan: plan),
      );

      await tester.tap(find.byKey(const Key('overflow_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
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
      expect(await buildPlanRepository(db).getPlan(plan.id), isNotNull);

      await tester.tap(find.byKey(const Key('archive_instead_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sheet_scroll')), findsNothing);
      final stored = await buildPlanRepository(db).getPlan(plan.id);
      expect(stored, isNotNull);
      expect(stored!.isArchived, isTrue);
    });

    testWidgets('subject mode shows the parent plan dropdown and Use plan '
        'color, which saves a null color', (tester) async {
      final plan = await harness.createPlan('BCS');

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, plan.id),
      );

      expect(find.text('Add subject'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('parent_plan_dropdown')), findsOneWidget);
      expect(find.byKey(const Key('use_plan_color_chip')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('name_field')), 'English');
      await tester.tap(find.byKey(const Key('color_swatch_Coral')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('use_plan_color_chip')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      final subject = harness.result! as Subject;
      expect(subject.name, 'English');
      expect(subject.planId, plan.id);
      expect(subject.color, isNull);
    });

    testWidgets('archived plans are not offered in the parent plan dropdown', (
      tester,
    ) async {
      final plan = await harness.createPlan('BCS');
      await harness.createPlan('Hidden', archived: true);

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, plan.id),
      );

      await tester.tap(find.byKey(const Key('parent_plan_dropdown')));
      await tester.pumpAndSettle();

      expect(find.text('General'), findsWidgets);
      expect(find.text('Hidden'), findsNothing);
    });

    testWidgets('moving a subject to a plan with the same name shows '
        'E_NAME_TAKEN', (tester) async {
      final source = await harness.createPlan('BCS');
      final target = await harness.createPlan('Math');
      final subject = await harness.createSubject(source.id, 'English');
      await harness.createSubject(target.id, 'English');

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null, subject: subject),
      );

      expect(find.text('Edit subject'), findsOneWidget);
      await tester.tap(find.byKey(const Key('parent_plan_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Math').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pumpAndSettle();

      expect(find.text('This name already exists.'), findsOneWidget);
      expect(find.byKey(const Key('edit_sheet_scroll')), findsOneWidget);
    });

    testWidgets('Save is disabled and shows progress while a save is in '
        'flight', (tester) async {
      final plan = await harness.createPlan('BCS');
      final gate = Completer<void>();

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null, plan: plan),
        planRepository: _GatedPlanRepository(harness.repo, gate),
      );

      final before = tester.widget<FilledButton>(
        find.byKey(const Key('save_button')),
      );
      expect(before.onPressed, isNotNull);
      expect(find.byKey(const Key('save_progress')), findsNothing);

      await tester.tap(find.byKey(const Key('save_button')));
      await tester.pump();

      final during = tester.widget<FilledButton>(
        find.byKey(const Key('save_button')),
      );
      expect(during.onPressed, isNull);
      expect(find.byKey(const Key('save_progress')), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_sheet_scroll')), findsNothing);
      expect((harness.result! as Plan).name, 'BCS');
    });

    testWidgets('the sheet surface uses the bottom sheet radius token', (
      tester,
    ) async {
      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, null),
      );

      final surface = tester.widget<DecoratedBox>(
        find.byKey(const Key('edit_sheet_surface')),
      );
      final decoration = surface.decoration as BoxDecoration;
      final radius = (decoration.borderRadius! as BorderRadius).topLeft;

      expect(radius.x, kRadiusBottomSheet);
      expect(kRadiusBottomSheet, 28);
    });

    testWidgets('renders at text scale 1.3 without overflow errors', (
      tester,
    ) async {
      final plan = await harness.createPlan('BCS');

      await harness.pump(
        tester,
        (context) => showPlanSubjectEditSheet(context, plan.id),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('edit_sheet_scroll')), findsOneWidget);
      expect(find.byKey(const Key('parent_plan_dropdown')), findsOneWidget);
      expect(find.byKey(const Key('save_button')), findsOneWidget);
    });
  });
}
