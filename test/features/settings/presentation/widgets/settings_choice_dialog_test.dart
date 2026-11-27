@Timeout(Duration(seconds: 20))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/settings/domain/settings_options.dart';
import 'package:studymates/features/settings/presentation/widgets/settings_choice_dialog.dart';

/// Opens the dialog from a real [BuildContext] and remembers its result.
final class _DialogHarness {
  Future<int?> result = Future<int?>.value();

  Future<void> open(
    WidgetTester tester, {
    required List<int> options,
    required int selected,
  }) async {
    late BuildContext dialogContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Builder(
          builder: (BuildContext context) {
            dialogContext = context;
            return const Scaffold(body: SizedBox.shrink());
          },
        ),
      ),
    );

    result = showSettingsChoiceDialog<int>(
      context: dialogContext,
      title: 'Unfinished session threshold',
      options: options,
      labelFor: formatHours,
      selected: selected,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('marks the selected option and shows every label', (
    WidgetTester tester,
  ) async {
    final _DialogHarness harness = _DialogHarness();
    await harness.open(tester, options: <int>[1, 2, 4, 8], selected: 4);

    expect(find.text('1 hour'), findsOneWidget);
    expect(find.text('2 hours'), findsOneWidget);
    expect(find.text('4 hours'), findsOneWidget);
    expect(find.text('8 hours'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    final ListTile selectedTile = tester.widget<ListTile>(
      find.byKey(const ValueKey<int>(4)),
    );
    expect(selectedTile.selected, isTrue);
    final ListTile otherTile = tester.widget<ListTile>(
      find.byKey(const ValueKey<int>(8)),
    );
    expect(otherTile.selected, isFalse);
  });

  testWidgets('picking an option returns its value and closes the dialog', (
    WidgetTester tester,
  ) async {
    final _DialogHarness harness = _DialogHarness();
    await harness.open(tester, options: <int>[1, 2, 4, 8], selected: 4);

    await tester.tap(find.byKey(const ValueKey<int>(8)));
    await tester.pump();
    expect(await harness.result.timeout(const Duration(seconds: 2)), 8);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('cancel returns null and changes nothing', (
    WidgetTester tester,
  ) async {
    final _DialogHarness harness = _DialogHarness();
    await harness.open(tester, options: <int>[1, 8], selected: 8);

    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    expect(await harness.result.timeout(const Duration(seconds: 2)), isNull);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('shows an out-of-list stored value and marks it selected', (
    WidgetTester tester,
  ) async {
    final _DialogHarness harness = _DialogHarness();
    await harness.open(tester, options: <int>[1, 2, 5, 8], selected: 5);

    expect(find.text('5 hours'), findsOneWidget);
    final ListTile tile = tester.widget<ListTile>(
      find.byKey(const ValueKey<int>(5)),
    );
    expect(tile.selected, isTrue);
  });

  testWidgets('every option keeps a 48 dp touch target', (
    WidgetTester tester,
  ) async {
    final _DialogHarness harness = _DialogHarness();
    await harness.open(tester, options: <int>[1, 2, 4, 8], selected: 4);

    for (final int option in <int>[1, 2, 4, 8]) {
      final Size size = tester.getSize(find.byKey(ValueKey<int>(option)));
      expect(size.height, greaterThanOrEqualTo(kMinTouchTarget));
    }
  });
}
