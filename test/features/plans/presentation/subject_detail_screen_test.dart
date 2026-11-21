import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';
import 'package:studymates/features/plans/presentation/subject_detail_screen.dart';
import 'package:studymates/features/plans/presentation/widgets/recent_sessions_section.dart';

import 'helpers/pump_plans_app.dart';

/// T-10 step 7: Subject Detail shows the subject, its plan and the placeholder
/// total.
void main() {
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
  });
}
