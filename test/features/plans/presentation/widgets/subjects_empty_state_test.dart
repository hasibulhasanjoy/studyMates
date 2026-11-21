import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/plans/presentation/widgets/subjects_empty_state.dart';

void main() {
  group('T-10 step 4: SubjectsEmptyState', () {
    testWidgets('shows the empty-plan line and Add subject button', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(body: SubjectsEmptyState(onAddSubject: () {})),
        ),
      );

      expect(find.text('No subjects yet. Add the first one.'), findsOneWidget);
      expect(find.text('Add subject'), findsOneWidget);
    });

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

      await tester.tap(find.byKey(const Key('empty_add_subject_button')));
      await tester.pumpAndSettle();

      expect(tapped, isTrue);
    });
  });
}
