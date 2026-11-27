import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/dashboard/presentation/widgets/study_sparkline.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/plans/presentation/plan_detail_screen.dart';
import 'package:studymates/features/plans/presentation/subject_detail_screen.dart';
import 'package:studymates/features/plans/presentation/widgets/plan_total_header.dart';
import 'package:studymates/features/plans/presentation/widgets/subject_list_tile.dart';

import '../../../support/session_seed.dart';
import '../../../support/tz_zone_rules.dart';
import 'helpers/pump_plans_app.dart';

/// T-10 step 5: Plan Detail shows the plan, its subjects and the archived
/// toggle.
void main() {
  setUpAll(tzdata.initializeTimeZones);

  group('T-10 step 5: PlanDetailScreen', () {
    testWidgets('shows the plan name and its subjects seeded through the '
        'repositories', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.createSubject(planId: bcs.id, name: 'English');
      await harness.createSubject(planId: bcs.id, name: 'Math');

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      expect(find.byType(PlanDetailScreen), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('BCS')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PlanTotalHeader),
          matching: find.text('BCS'),
        ),
        findsOneWidget,
      );
      expect(find.text('Subjects'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Math'), findsOneWidget);
      expect(find.byType(SubjectListTile), findsNWidgets(2));

      await unmountPlansApp(tester);
    });

    testWidgets('an empty plan shows the subjects empty state', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      expect(find.text(EmptyStateCopy.planNoSubjects), findsOneWidget);
      expect(find.text(EmptyStateCopy.addSubject), findsOneWidget);
      expect(find.byType(SubjectListTile), findsNothing);

      await unmountPlansApp(tester);
    });

    testWidgets('an archived subject is hidden by default, then appears below '
        'the active ones after the toggle', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.createSubject(planId: bcs.id, name: 'English');
      final archived = await harness.createSubject(
        planId: bcs.id,
        name: 'Aardvark',
      );
      await harness.subjectRepository.setSubjectArchived(
        archived.id,
        archived: true,
      );

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      expect(find.text('English'), findsOneWidget);
      expect(find.text('Aardvark'), findsNothing);
      expect(find.text('Archived'), findsNothing);

      await tester.tap(find.byKey(const Key('plan_show_archived_toggle')));
      await tester.pumpAndSettle();

      expect(find.text('Aardvark'), findsOneWidget);
      expect(find.text('Archived'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Aardvark')).dy,
        greaterThan(tester.getTopLeft(find.text('English')).dy),
        reason: 'archived subjects are listed below the active ones',
      );

      await unmountPlansApp(tester);
    });

    testWidgets('tapping a subject row lands on the Subject Detail route', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.createSubject(planId: bcs.id, name: 'English');

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();

      expect(find.byType(SubjectDetailScreen), findsOneWidget);

      await unmountPlansApp(tester);
    });

    testWidgets('updates live when a subject is added through the repository', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));
      expect(find.text('Math'), findsNothing);

      await harness.createSubject(planId: bcs.id, name: 'Math');
      await tester.pumpAndSettle();

      expect(find.text('Math'), findsOneWidget);

      await unmountPlansApp(tester);
    });

    testWidgets('an archived plan shows the Archived label in the header', (
      tester,
    ) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      await harness.planRepository.setPlanArchived(bcs.id, archived: true);

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      expect(
        find.descendant(
          of: find.byType(PlanTotalHeader),
          matching: find.text('Archived'),
        ),
        findsOneWidget,
      );

      await unmountPlansApp(tester);
    });

    testWidgets('the header, subject totals and sparkline come from stats', (
      tester,
    ) async {
      final TzZoneRules dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
      final int noon = dhaka.fromWallClock(
        const DateOnly(2026, 11, 9),
        12 * 60,
      );
      final int mondayStart = dhaka.fromWallClock(
        const DateOnly(2026, 11, 9),
        8 * 60,
      );
      final int sundayStart = dhaka.fromWallClock(
        const DateOnly(2026, 11, 8),
        8 * 60,
      );

      final harness = await pumpPlansApp(
        tester,
        overrides: [
          zoneRulesProvider.overrideWithValue(dhaka),
          clockProvider.overrideWithValue(() => noon),
        ],
      );
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await seedSession(
        harness.db,
        id: 'english-1',
        planId: bcs.id,
        subjectId: english.id,
        startedAt: mondayStart,
        endedAt: mondayStart + 60 * 60000,
        segments: [(mondayStart, mondayStart + 60 * 60000)],
      );
      await seedSession(
        harness.db,
        id: 'no-subject',
        planId: bcs.id,
        startedAt: sundayStart,
        endedAt: sundayStart + 30 * 60000,
        segments: [(sundayStart, sundayStart + 30 * 60000)],
      );

      await harness.pumpAt(tester, AppRoutes.planDetailPath(bcs.id));

      expect(
        find.descendant(
          of: find.byType(PlanTotalHeader),
          matching: find.text('1h 30m'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(SubjectListTile),
          matching: find.text('1h 0m'),
        ),
        findsOneWidget,
      );
      final StudySparkline sparkline = tester.widget<StudySparkline>(
        find.byType(StudySparkline),
      );
      expect(sparkline.points, hasLength(7));
      expect(sparkline.points.last.durationMs, 60 * 60000);
      expect(sparkline.points[5].durationMs, 30 * 60000);

      await unmountPlansApp(tester);
    });
  });
}
