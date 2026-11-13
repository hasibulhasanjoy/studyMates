import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/plans/presentation/widgets/recent_sessions_section.dart';

void main() {
  group('T-10 step 4: RecentSessionsSection', () {
    testWidgets('renders its title and placeholder text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: const Scaffold(body: RecentSessionsSection()),
        ),
      );

      expect(find.text('Recent sessions'), findsOneWidget);
      expect(
        find.text('No sessions yet. Ready when you are.'),
        findsOneWidget,
      );
    });
  });
}