import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';
import 'package:studymates/features/plans/presentation/widgets/subjects_empty_state.dart';

void main() {
  group('T-37 SubjectsEmptyState', () {
    testWidgets('shows the shared empty-plan line and Add subject', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(body: SubjectsEmptyState(onAddSubject: () {})),
        ),
      );

      expect(find.text(EmptyStateCopy.planNoSubjects), findsOneWidget);
      expect(find.text(EmptyStateCopy.addSubject), findsOneWidget);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('fires the callback when the button is tapped', (tester) async {
      var tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: SubjectsEmptyState(onAddSubject: () => tapped = true),
          ),
        ),
      );

      await tester.tap(find.text(EmptyStateCopy.addSubject));
      await tester.pump();

      expect(tapped, isTrue);
    }, timeout: const Timeout(Duration(seconds: 30)));

    testWidgets('an archived plan hides the action', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: const Scaffold(body: SubjectsEmptyState(onAddSubject: null)),
        ),
      );

      expect(find.text(EmptyStateCopy.planNoSubjects), findsOneWidget);
      expect(find.text(EmptyStateCopy.addSubject), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}
