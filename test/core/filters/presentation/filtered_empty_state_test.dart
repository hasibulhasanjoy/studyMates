@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/filters/presentation/filtered_empty_state.dart';
import 'package:studymates/core/theme/app_theme.dart';

void main() {
  Future<void> pumpState(
    WidgetTester tester, {
    required VoidCallback onClear,
    String? title,
    String? body,
    double textScale = 1,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: FilteredEmptyState(
            onClear: onClear,
            title: title ?? kFilteredEmptyTitle,
            body: body ?? kFilteredEmptyBody,
          ),
        ),
      ),
    );
  }

  group('T-33 FilteredEmptyState', () {
    testWidgets('shows the filter copy and a clear action', (tester) async {
      int clears = 0;
      await pumpState(tester, onClear: () => clears++);

      expect(find.byIcon(Icons.filter_alt_off_outlined), findsOneWidget);
      expect(find.text(kFilteredEmptyTitle), findsOneWidget);
      expect(find.text(kFilteredEmptyBody), findsOneWidget);
      expect(find.text(kClearFiltersLabel), findsOneWidget);

      await tester.tap(find.byKey(const Key('filtered_empty_clear_button')));
      expect(clears, 1);
    });

    testWidgets('accepts a screen-specific title and body', (tester) async {
      int clears = 0;
      await pumpState(
        tester,
        onClear: () => clears++,
        title: 'No stats for this filter.',
        body: 'Try another plan or subject.',
      );

      expect(find.text('No stats for this filter.'), findsOneWidget);
      expect(find.text('Try another plan or subject.'), findsOneWidget);
      expect(find.text(kFilteredEmptyTitle), findsNothing);
    });

    testWidgets('fits a 2x text scale without overflowing', (tester) async {
      await pumpState(
        tester,
        onClear: () {},
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      expect(find.text(kFilteredEmptyTitle), findsOneWidget);
    });
  });
}
