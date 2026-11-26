import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/logs/presentation/session_detail_screen.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';
import 'package:studymates/features/plans/presentation/subject_detail_screen.dart';
import 'package:studymates/features/plans/presentation/widgets/recent_sessions_section.dart';

import '../../../support/session_seed.dart';
import '../../../support/tz_zone_rules.dart';
import 'helpers/pump_plans_app.dart';

/// T-10 step 7: Subject Detail shows the subject, its plan and the placeholder
/// total.
void main() {
  setUpAll(tzdata.initializeTimeZones);

  group('T-10 step 7: SubjectDetailScreen', () {
    Color dotColor(WidgetTester tester) {
      final container = tester.widget<Container>(
        find.byKey(const Key('subject_detail_color_dot')),
      );
      final decoration = container.decoration! as BoxDecoration;
      return decoration.color!;
    }

    testWidgets('shows the subject name, the parent plan name and 0m', (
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

      expect(find.byType(SubjectDetailScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('English'),
        ),
        findsOneWidget,
      );
      expect(find.text('BCS › English'), findsOneWidget);
      expect(find.text('0m'), findsOneWidget);
      expect(find.byType(RecentSessionsSection), findsOneWidget);

      await unmountPlansApp(tester);
    });

    testWidgets('the color dot inherits the plan color, then uses the override '
        'when set', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final inherited = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      final overridden = await harness.createSubject(
        planId: bcs.id,
        name: 'Math',
        color: kSubjectCoral.toARGB32(),
      );

      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, inherited.id),
      );
      expect(dotColor(tester), Color(subjectDisplayColor(bcs.color, null)));

      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, overridden.id),
      );
      expect(dotColor(tester), kSubjectCoral);

      await unmountPlansApp(tester);
    });

    testWidgets('an archived subject shows the Archived label', (tester) async {
      final harness = await pumpPlansApp(tester);
      final bcs = await harness.createPlan('BCS');
      final english = await harness.createSubject(
        planId: bcs.id,
        name: 'English',
      );
      await harness.subjectRepository.setSubjectArchived(
        english.id,
        archived: true,
      );

      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );

      expect(find.text('Archived'), findsOneWidget);

      await unmountPlansApp(tester);
    });

    testWidgets('the header total and recent sessions come from the stats '
        'providers and a row opens Session Detail', (tester) async {
      final TzZoneRules dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
      final int noon = dhaka.fromWallClock(
        const DateOnly(2026, 11, 9),
        12 * 60,
      );
      final int monday = dhaka.fromWallClock(
        const DateOnly(2026, 11, 9),
        8 * 60,
      );
      final int sunday = dhaka.fromWallClock(
        const DateOnly(2026, 11, 8),
        9 * 60,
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
        id: 'session-new',
        planId: bcs.id,
        subjectId: english.id,
        startedAt: monday,
        endedAt: monday + 90 * 60000,
        segments: [(monday, monday + 90 * 60000)],
      );
      await seedSession(
        harness.db,
        id: 'session-old',
        planId: bcs.id,
        subjectId: english.id,
        startedAt: sunday,
        endedAt: sunday + 30 * 60000,
        segments: [(sunday, sunday + 30 * 60000)],
      );

      await harness.pumpAt(
        tester,
        AppRoutes.subjectDetailPath(bcs.id, english.id),
      );

      expect(
        find.descendant(
          of: find.byType(SubjectDetailScreen),
          matching: find.text('2h 0m'),
        ),
        findsOneWidget,
      );
      const String newestLine = 'Mon 9 Nov · 8:00 AM – 9:30 AM · 1h 30m';
      expect(find.text(newestLine), findsOneWidget);
      expect(find.text('Sun 8 Nov · 9:00 AM – 9:30 AM · 30m'), findsOneWidget);

      await tester.tap(find.text(newestLine));
      await tester.pumpAndSettle();
      expect(find.byType(SessionDetailScreen), findsOneWidget);

      await unmountPlansApp(tester);
    });
  });
}
