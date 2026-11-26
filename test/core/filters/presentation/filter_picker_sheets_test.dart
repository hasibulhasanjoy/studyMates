@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/filters/presentation/filter_picker_sheets.dart';
import 'package:studymates/core/filters/presentation/resolved_filter_provider.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';

import '../../../support/filter_fixture.dart';

/// Which sheet a harness opens.
enum SheetKind { plan, subject }

/// Hosts a button that opens one sheet and records its result.
class FilterSheetHarness {
  FilterScopeChoice? result;
  int opens = 0;

  Future<void> pump(
    WidgetTester tester, {
    required SheetKind kind,
    List<Plan>? plans,
    List<Subject>? subjects,
    Stream<List<Plan>>? planStream,
    Stream<List<Subject>>? subjectStream,
    String? selectedPlanId,
    String? selectedSubjectId,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          filterPlansProvider.overrideWith(
            (Ref ref) =>
                planStream ??
                Stream<List<Plan>>.value(plans ?? fixturePlans()),
          ),
          filterSubjectsProvider.overrideWith(
            (Ref ref) =>
                subjectStream ??
                Stream<List<Subject>>.value(subjects ?? fixtureSubjects()),
          ),
        ],
        child: MaterialApp(
          theme: lightTheme,
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    opens++;
                    result = switch (kind) {
                      SheetKind.plan => await showPlanFilterSheet(
                        context,
                        selectedPlanId: selectedPlanId,
                      ),
                      SheetKind.subject => await showSubjectFilterSheet(
                        context,
                        selectedPlanId: selectedPlanId,
                        selectedSubjectId: selectedSubjectId,
                      ),
                    };
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.pump();
  }
}

void main() {
  group('T-33 PlanFilterSheet', () {
    testWidgets('lists every plan by name, archived marked', (tester) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(tester, kind: SheetKind.plan);

      expect(find.text('Filter by plan'), findsOneWidget);
      expect(find.byKey(const Key('filter_plan_list')), findsOneWidget);
      final List<String?> labels = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const Key('filter_plan_list')),
              matching: find.byType(Text),
            ),
          )
          .map((Text text) => text.data)
          .toList();
      expect(labels, <String>[
        'All plans',
        'BCS',
        'General',
        'IELTS',
        'Old',
        'Archived',
      ]);
      expect(
        find.byKey(const Key('filter_plan_archived_$kOldPlanId')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('filter_plan_archived_$kBcsPlanId')),
        findsNothing,
      );
    });

    testWidgets('a plan tap returns its id, archived plans included', (
      tester,
    ) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(tester, kind: SheetKind.plan);

      await tester.tap(find.byKey(const Key('filter_plan_$kBcsPlanId')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(harness.result, const PlanScopeChoice(kBcsPlanId));

      final FilterSheetHarness archived = FilterSheetHarness();
      await archived.pump(tester, kind: SheetKind.plan);
      await tester.tap(find.byKey(const Key('filter_plan_$kOldPlanId')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(archived.result, const PlanScopeChoice(kOldPlanId));
    });

    testWidgets('All plans is checked when nothing is selected', (
      tester,
    ) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(tester, kind: SheetKind.plan);

      final Finder allRow = find.byKey(const Key('filter_plan_all'));
      expect(
        find.descendant(of: allRow, matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
      await tester.tap(allRow);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(harness.result, const ClearScopeChoice());
    });

    testWidgets('the selected plan is checked', (tester) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(
        tester,
        kind: SheetKind.plan,
        selectedPlanId: kBcsPlanId,
      );

      expect(
        find.descendant(
          of: find.byKey(const Key('filter_plan_$kBcsPlanId')),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('filter_plan_all')),
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
    });

    testWidgets('rows meet the 48dp touch target', (tester) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(tester, kind: SheetKind.plan);

      final Size size = tester.getSize(
        find.byKey(const Key('filter_plan_$kBcsPlanId')),
      );
      expect(size.height, greaterThanOrEqualTo(kMinTouchTarget));
    });
  });

  group('T-33 SubjectFilterSheet', () {
    testWidgets('groups subjects under plans and keeps empty plans', (
      tester,
    ) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(tester, kind: SheetKind.subject);

      expect(find.text('Filter by subject'), findsOneWidget);
      expect(
        find.byKey(const Key('filter_plan_header_$kBcsPlanId')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('filter_plan_header_plan-general')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('filter_subject_none_plan-general')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('filter_subject_$kBcsEnglishId')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('filter_subject_$kBcsMathId')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('filter_subject_$kIeltsEnglishId')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('filter_plan_archived_$kOldPlanId')),
        findsOneWidget,
      );
    });

    testWidgets('a subject tap returns its plan and subject ids', (
      tester,
    ) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(tester, kind: SheetKind.subject);

      await tester.tap(
        find.byKey(const Key('filter_subject_$kBcsEnglishId')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        harness.result,
        const SubjectScopeChoice(
          planId: kBcsPlanId,
          subjectId: kBcsEnglishId,
        ),
      );
    });

    testWidgets('All subjects clears and is checked without a subject', (
      tester,
    ) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(tester, kind: SheetKind.subject);

      final Finder allRow = find.byKey(const Key('filter_subject_all'));
      expect(
        find.descendant(of: allRow, matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
      await tester.tap(allRow);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(harness.result, const ClearScopeChoice());
    });

    testWidgets(
      'the selected subject is checked and an archived subject is flagged',
      (tester) async {
        final Subject archived = fixtureSubject(
          id: 'subject-bcs-archived',
          planId: kBcsPlanId,
          name: 'History',
          isArchived: true,
        );
        final FilterSheetHarness harness = FilterSheetHarness();
        await harness.pump(
          tester,
          kind: SheetKind.subject,
          subjects: <Subject>[...fixtureSubjects(), archived],
          selectedPlanId: kBcsPlanId,
          selectedSubjectId: kBcsEnglishId,
        );

        expect(
          find.descendant(
            of: find.byKey(const Key('filter_subject_$kBcsEnglishId')),
            matching: find.byIcon(Icons.check),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const Key('filter_subject_archived_subject-bcs-archived'),
          ),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('filter_subject_subject-bcs-archived')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          harness.result,
          const SubjectScopeChoice(
            planId: kBcsPlanId,
            subjectId: 'subject-bcs-archived',
          ),
        );
      },
    );

    testWidgets('adapts to a 2x text scale without overflowing', (
      tester,
    ) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(tester, kind: SheetKind.subject, textScale: 2);

      expect(tester.takeException(), isNull);
      expect(find.text('Filter by subject'), findsOneWidget);
    });
  });

  group('T-33 sheet states', () {
    testWidgets('shows a loading indicator while the lists load', (
      tester,
    ) async {
      final StreamController<List<Plan>> plans = StreamController<List<Plan>>();
      final StreamController<List<Subject>> subjects =
          StreamController<List<Subject>>();
      addTearDown(() {
        unawaited(plans.close());
        unawaited(subjects.close());
      });
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(
        tester,
        kind: SheetKind.plan,
        planStream: plans.stream,
        subjectStream: subjects.stream,
      );

      expect(find.byKey(const Key('filter_sheet_loading')), findsOneWidget);
    });

    testWidgets('shows a friendly error when the plans fail', (tester) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(
        tester,
        kind: SheetKind.plan,
        planStream: Stream<List<Plan>>.error(StateError('plans down')),
      );

      expect(find.byKey(const Key('filter_sheet_error')), findsOneWidget);
      expect(
        find.text("We couldn't load your plans. Please try again."),
        findsOneWidget,
      );
    });

    testWidgets('shows a friendly error when the subjects fail', (
      tester,
    ) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(
        tester,
        kind: SheetKind.subject,
        subjectStream: Stream<List<Subject>>.error(StateError('subjects down')),
      );

      expect(find.byKey(const Key('filter_sheet_error')), findsOneWidget);
      expect(
        find.text("We couldn't load your subjects. Please try again."),
        findsOneWidget,
      );
    });

    testWidgets('dismissing returns null', (tester) async {
      final FilterSheetHarness harness = FilterSheetHarness();
      await harness.pump(tester, kind: SheetKind.plan);

      await tester.tapAt(const Offset(20, 20));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(harness.result, isNull);
      expect(harness.opens, 1);
    });
  });
}
