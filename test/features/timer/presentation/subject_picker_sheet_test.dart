import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/core/widgets/app_error_state.dart';
import 'package:studymates/core/widgets/app_loading.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/dashboard/presentation/providers/entity_totals_providers.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/timer/domain/subject_picker_logic.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';
import 'package:studymates/features/timer/presentation/subject_picker_providers.dart';
import 'package:studymates/features/timer/presentation/subject_picker_sheet.dart';

Plan makePlan(
  String id,
  String name, {
  bool archived = false,
  bool isDefault = false,
  int color = 0xFF5B5BD6,
}) => Plan(
  id: id,
  name: name,
  color: color,
  icon: 'book',
  isArchived: archived,
  isDefault: isDefault,
  createdAt: 0,
  updatedAt: 0,
);

Subject makeSubject(
  String id,
  String planId,
  String name, {
  bool archived = false,
  int? color,
}) => Subject(
  id: id,
  planId: planId,
  name: name,
  color: color,
  isArchived: archived,
  createdAt: 0,
  updatedAt: 0,
);

List<Plan> defaultPlans() => [
  makePlan('gen', 'General', isDefault: true),
  makePlan('bcs', 'BCS'),
  makePlan('old', 'Old', archived: true),
];

List<Subject> defaultSubjects() => [
  makeSubject('bcs-eng', 'bcs', 'English'),
  makeSubject('bcs-dsa', 'bcs', 'DSA'),
  makeSubject('bcs-math', 'bcs', 'Math', archived: true),
  makeSubject('old-hist', 'old', 'History'),
];

SubjectPickerData buildData({
  List<Plan>? plans,
  List<Subject>? subjects,
  List<SubjectSelection>? recentSelections,
  SubjectSelection? lastUsed,
}) => SubjectPickerData(
  plans: plans ?? defaultPlans(),
  subjects: subjects ?? defaultSubjects(),
  recentSelections: recentSelections ?? const [],
  lastUsed: lastUsed,
);

/// Pumps a host button that opens the picker through [showSubjectPicker] and
/// records the value it returns.
class PickerHarness {
  SubjectSelection? result;
  int createSubjectCalls = 0;
  String? lastInitialPlanId;
  SubjectSelection? createSubjectResult;

  Future<void> pump(
    WidgetTester tester, {
    required SubjectPickerData data,
    AsyncValue<SubjectPickerData>? asyncValue,
    SubjectSelection? current,
    ThemeData? theme,
    double textScale = 1,
    bool settle = true,
    AsyncValue<int> Function(String planId)? total,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          subjectPickerDataProvider.overrideWith(
            (ref) => asyncValue ?? AsyncValue.data(data),
          ),
          planTotalMsProvider.overrideWith(
            (ref, id) => total?.call(id) ?? const AsyncData<int>(0),
          ),
          createSubjectFlowProvider.overrideWithValue((
            BuildContext context, {
            required String initialPlanId,
          }) async {
            createSubjectCalls++;
            lastInitialPlanId = initialPlanId;
            return createSubjectResult;
          }),
        ],
        child: MaterialApp(
          theme: theme ?? lightTheme,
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
                    result = await showSubjectPicker(context, current: current);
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
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
    }
  }
}

bool rowIsSelected(WidgetTester tester, String rowKey) {
  final finder = find.ancestor(
    of: find.byKey(Key(rowKey)),
    matching: find.byType(Semantics),
  );
  final semantics = tester.widget<Semantics>(finder.first);
  return semantics.properties.selected ?? false;
}

void main() {
  group('T-13: subject picker sheet', () {
    late PickerHarness harness;

    setUp(() => harness = PickerHarness());

    testWidgets('renders plan headers, No subject rows and subjects; archived '
        'items are absent', (tester) async {
      await harness.pump(tester, data: buildData());

      expect(find.text('Choose subject'), findsOneWidget);
      expect(find.byKey(const Key('picker_plan_header_gen')), findsOneWidget);
      expect(find.byKey(const Key('picker_plan_header_bcs')), findsOneWidget);
      expect(
        find.byKey(const Key('picker_no_subject_row_gen')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('picker_no_subject_row_bcs')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('picker_subject_row_bcs-eng')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('picker_subject_row_bcs-dsa')),
        findsOneWidget,
      );

      // Archived plan, its subject and an archived subject are hidden.
      expect(find.text('Old'), findsNothing);
      expect(find.text('History'), findsNothing);
      expect(find.text('Math'), findsNothing);
    });

    testWidgets('each plan header shows its own lifetime total', (
      tester,
    ) async {
      await harness.pump(
        tester,
        data: buildData(),
        total: (String id) => AsyncData<int>(id == 'bcs' ? 9000000 : 0),
      );

      expect(find.text('2h 30m'), findsOneWidget);
      expect(find.text('0m'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('picker_plan_header_bcs')),
          matching: find.text('2h 30m'),
        ),
        findsOneWidget,
      );

      await harness.pump(
        tester,
        data: buildData(),
        total: (String id) => const AsyncLoading<int>(),
      );
      expect(find.text('–'), findsNWidgets(2));
      expect(find.text('0m'), findsNothing);
    });
    testWidgets('tapping a subject pops with that plan + subject', (
      tester,
    ) async {
      await harness.pump(tester, data: buildData());

      await tester.ensureVisible(
        find.byKey(const Key('picker_subject_row_bcs-eng')),
      );
      await tester.tap(find.byKey(const Key('picker_subject_row_bcs-eng')));
      await tester.pumpAndSettle();

      expect(
        harness.result,
        const SubjectSelection(planId: 'bcs', subjectId: 'bcs-eng'),
      );
      expect(find.byKey(const Key('picker_list')), findsNothing);
    });

    testWidgets('tapping No subject pops with the plan and a null subject', (
      tester,
    ) async {
      await harness.pump(tester, data: buildData());

      await tester.tap(find.byKey(const Key('picker_no_subject_row_bcs')));
      await tester.pumpAndSettle();

      expect(harness.result, const SubjectSelection(planId: 'bcs'));
    });

    testWidgets('a Recent chip pops with its selection; the row is hidden when '
        'there are no recents', (tester) async {
      await harness.pump(tester, data: buildData());
      expect(find.text('Recent'), findsNothing);

      final harness2 = PickerHarness();
      await harness2.pump(
        tester,
        data: buildData(
          recentSelections: const [
            SubjectSelection(planId: 'bcs', subjectId: 'bcs-eng'),
            SubjectSelection(planId: 'gen'),
          ],
        ),
      );

      expect(find.text('Recent'), findsOneWidget);
      // The no-subject chip shows the plan name only (D8).
      expect(find.text('General'), findsWidgets);

      await tester.tap(find.byKey(const Key('picker_recent_chip_0')));
      await tester.pumpAndSettle();

      expect(
        harness2.result,
        const SubjectSelection(planId: 'bcs', subjectId: 'bcs-eng'),
      );
    });

    testWidgets('search filters the list, clearing restores it, and no match '
        'shows the friendly message with the button still visible', (
      tester,
    ) async {
      await harness.pump(tester, data: buildData());

      await tester.enterText(
        find.byKey(const Key('picker_search_field')),
        'eng',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('picker_subject_row_bcs-eng')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('picker_subject_row_bcs-dsa')), findsNothing);
      // General has no matching subjects and its name does not match.
      expect(find.byKey(const Key('picker_plan_header_gen')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('picker_search_field')),
        'zzz',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('picker_no_matches')), findsOneWidget);
      expect(find.text(EmptyStateCopy.pickerNoMatch('zzz')), findsOneWidget);
      expect(find.byKey(const Key('picker_new_subject_button')), findsNothing);

      await tester.tap(find.text(EmptyStateCopy.newSubject));
      await tester.pump();
      expect(harness.createSubjectCalls, 1);
      expect(harness.lastInitialPlanId, 'gen');

      await tester.tap(find.byKey(const Key('picker_search_clear')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('picker_subject_row_bcs-dsa')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('picker_no_matches')), findsNothing);
    });

    testWidgets('a picker with no subjects shows the shared empty state and '
        'keeps the plan choice', (tester) async {
      await harness.pump(tester, data: buildData(subjects: const []));

      expect(find.byKey(const Key('picker_no_subjects')), findsOneWidget);
      expect(find.text(EmptyStateCopy.pickerNoSubjects), findsOneWidget);
      expect(
        find.byKey(const Key('picker_no_subject_row_gen')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('picker_new_subject_button')), findsNothing);

      await tester.tap(find.text(EmptyStateCopy.newSubject));
      await tester.pump();

      expect(harness.createSubjectCalls, 1);
      expect(harness.lastInitialPlanId, 'gen');
    });

    testWidgets('a plan with no subjects gets an inline hint', (tester) async {
      await harness.pump(
        tester,
        data: buildData(subjects: [makeSubject('bcs-eng', 'bcs', 'English')]),
      );

      expect(
        find.byKey(const Key('picker_plan_no_subjects_gen')),
        findsOneWidget,
      );
      expect(find.text(EmptyStateCopy.pickerPlanNoSubjects), findsOneWidget);
      expect(
        find.byKey(const Key('picker_plan_no_subjects_bcs')),
        findsNothing,
      );
    });

    testWidgets('loading shows AppLoading and an error shows AppErrorState', (
      tester,
    ) async {
      await harness.pump(
        tester,
        data: buildData(),
        asyncValue: const AsyncLoading<SubjectPickerData>(),
        settle: false,
      );
      expect(find.byType(AppLoading), findsOneWidget);

      await harness.pump(
        tester,
        data: buildData(),
        asyncValue: AsyncError<SubjectPickerData>(
          StateError('picker exploded'),
          StackTrace.empty,
        ),
      );
      expect(find.byType(AppErrorState), findsOneWidget);
      expect(find.text(EmptyStateCopy.errorGeneric), findsOneWidget);
      expect(find.text('picker exploded'), findsNothing);
    });

    testWidgets('tapping a plan header collapses its rows and expands again; a '
        'collapsed group is shown while searching', (tester) async {
      await harness.pump(tester, data: buildData());

      expect(
        find.byKey(const Key('picker_subject_row_bcs-eng')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('picker_plan_header_bcs')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('picker_subject_row_bcs-eng')), findsNothing);

      await tester.tap(find.byKey(const Key('picker_plan_header_bcs')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('picker_subject_row_bcs-eng')),
        findsOneWidget,
      );

      // Collapse again, then search: the matching group is shown expanded.
      await tester.tap(find.byKey(const Key('picker_plan_header_bcs')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('picker_subject_row_bcs-eng')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('picker_search_field')),
        'bcs',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('picker_subject_row_bcs-eng')),
        findsOneWidget,
      );
    });

    testWidgets('the current selection shows a check and Semantics(selected)', (
      tester,
    ) async {
      await harness.pump(
        tester,
        data: buildData(),
        current: const SubjectSelection(planId: 'bcs', subjectId: 'bcs-eng'),
      );

      expect(
        find.byKey(const Key('picker_subject_row_bcs-eng_check')),
        findsOneWidget,
      );
      expect(rowIsSelected(tester, 'picker_subject_row_bcs-eng'), isTrue);
      expect(rowIsSelected(tester, 'picker_subject_row_bcs-dsa'), isFalse);
    });

    testWidgets('when current is null the validated last-used pair is '
        'highlighted', (tester) async {
      await harness.pump(
        tester,
        data: buildData(
          lastUsed: const SubjectSelection(planId: 'bcs', subjectId: 'bcs-eng'),
        ),
      );

      expect(
        find.byKey(const Key('picker_subject_row_bcs-eng_check')),
        findsOneWidget,
      );
    });

    testWidgets('New subject: a created subject pops the picker with it', (
      tester,
    ) async {
      harness.createSubjectResult = const SubjectSelection(
        planId: 'bcs',
        subjectId: 'bcs-new',
      );

      await harness.pump(
        tester,
        data: buildData(),
        current: const SubjectSelection(planId: 'bcs'),
      );

      await tester.tap(find.byKey(const Key('picker_new_subject_button')));
      await tester.pumpAndSettle();

      expect(harness.createSubjectCalls, 1);
      expect(harness.lastInitialPlanId, 'bcs');
      expect(
        harness.result,
        const SubjectSelection(planId: 'bcs', subjectId: 'bcs-new'),
      );
      expect(find.byKey(const Key('picker_new_subject_button')), findsNothing);
    });

    testWidgets('New subject: cancelling keeps the picker open', (
      tester,
    ) async {
      harness.createSubjectResult = null;

      await harness.pump(tester, data: buildData());

      await tester.tap(find.byKey(const Key('picker_new_subject_button')));
      await tester.pumpAndSettle();

      expect(harness.createSubjectCalls, 1);
      expect(harness.result, isNull);
      expect(
        find.byKey(const Key('picker_new_subject_button')),
        findsOneWidget,
      );
    });

    testWidgets('dismissing the sheet returns null', (tester) async {
      await harness.pump(tester, data: buildData());

      // Tap the barrier above the sheet.
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(harness.result, isNull);
      expect(find.byKey(const Key('picker_list')), findsNothing);
    });

    testWidgets('headers, rows and chips are at least 48 dp high', (
      tester,
    ) async {
      await harness.pump(
        tester,
        data: buildData(
          recentSelections: const [
            SubjectSelection(planId: 'bcs', subjectId: 'bcs-eng'),
          ],
        ),
      );

      expect(
        tester.getSize(find.byKey(const Key('picker_plan_header_bcs'))).height,
        greaterThanOrEqualTo(kMinTouchTarget),
      );
      expect(
        tester
            .getSize(find.byKey(const Key('picker_no_subject_row_bcs')))
            .height,
        greaterThanOrEqualTo(kMinTouchTarget),
      );
      expect(
        tester
            .getSize(find.byKey(const Key('picker_subject_row_bcs-eng')))
            .height,
        greaterThanOrEqualTo(kMinTouchTarget),
      );
      expect(
        tester.getSize(find.byKey(const Key('picker_recent_chip_0'))).height,
        greaterThanOrEqualTo(kMinTouchTarget),
      );
    });

    testWidgets('renders at text scale 1.3 with a long Bangla name without '
        'overflow errors', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      const bangla =
          'বাংলা ভাষা ও সাহিত্য বিষয়ক অত্যন্ত দীর্ঘ একটি বিষয়ের নাম';

      await harness.pump(
        tester,
        data: buildData(
          subjects: [
            makeSubject('bcs-eng', 'bcs', 'English'),
            makeSubject('bcs-bn', 'bcs', bangla),
          ],
        ),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('picker_subject_row_bcs-bn')),
        findsOneWidget,
      );
    });

    testWidgets('smoke test renders in light and dark themes', (tester) async {
      await harness.pump(tester, data: buildData(), theme: lightTheme);
      expect(tester.takeException(), isNull);
      expect(find.text('Choose subject'), findsOneWidget);

      final darkHarness = PickerHarness();
      await darkHarness.pump(tester, data: buildData(), theme: darkTheme);
      expect(tester.takeException(), isNull);
      expect(find.text('Choose subject'), findsOneWidget);
    });
  });
}
