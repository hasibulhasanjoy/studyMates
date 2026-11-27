@Timeout(Duration(seconds: 20))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/settings/domain/settings_options.dart';
import 'package:studymates/features/settings/presentation/widgets/value_choice_tile.dart';

const List<int> hours = kUnfinishedThresholdHourPresets;

Future<void> pumpTile(
  WidgetTester tester, {
  required int value,
  required ValueChanged<int> onChanged,
  List<int> presets = hours,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Scaffold(
        body: ValueChoiceTile(
          title: 'Unfinished session threshold',
          subtitle: 'Ask to set an end time after this long.',
          value: value,
          presets: presets,
          formatValue: formatHours,
          onChanged: onChanged,
        ),
      ),
    ),
  );
}

Future<void> openDialog(WidgetTester tester) async {
  await tester.tap(find.text('Unfinished session threshold'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('shows the title, subtitle and formatted value', (
    WidgetTester tester,
  ) async {
    await pumpTile(tester, value: 8, onChanged: (_) {});

    expect(find.text('Unfinished session threshold'), findsOneWidget);
    expect(
      find.text('Ask to set an end time after this long.'),
      findsOneWidget,
    );
    expect(find.text('8 hours'), findsOneWidget);
  });

  testWidgets('opens the dialog with the stored value selected', (
    WidgetTester tester,
  ) async {
    await pumpTile(tester, value: 8, onChanged: (_) {});
    await openDialog(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    final ListTile selected = tester.widget<ListTile>(
      find.byKey(const ValueKey<int>(8)),
    );
    expect(selected.selected, isTrue);
    expect(find.text('1 hour'), findsOneWidget);
    expect(find.text('24 hours'), findsOneWidget);
  });

  testWidgets('picking a preset reports it', (WidgetTester tester) async {
    final List<int> changes = <int>[];
    await pumpTile(tester, value: 8, onChanged: changes.add);
    await openDialog(tester);

    await tester.tap(find.byKey(const ValueKey<int>(12)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(changes, <int>[12]);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('picking the current value reports nothing', (
    WidgetTester tester,
  ) async {
    final List<int> changes = <int>[];
    await pumpTile(tester, value: 8, onChanged: changes.add);
    await openDialog(tester);

    await tester.tap(find.byKey(const ValueKey<int>(8)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(changes, isEmpty);
  });

  testWidgets('cancel reports nothing', (WidgetTester tester) async {
    final List<int> changes = <int>[];
    await pumpTile(tester, value: 8, onChanged: changes.add);
    await openDialog(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(changes, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('an out-of-list stored value is shown and selected', (
    WidgetTester tester,
  ) async {
    await pumpTile(tester, value: 5, onChanged: (_) {});
    expect(find.text('5 hours'), findsOneWidget);

    await openDialog(tester);
    final ListTile tile = tester.widget<ListTile>(
      find.byKey(const ValueKey<int>(5)),
    );
    expect(tile.selected, isTrue);
  });

  testWidgets('keeps a 48 dp touch target', (WidgetTester tester) async {
    await pumpTile(tester, value: 8, onChanged: (_) {});

    expect(
      tester.getSize(find.byType(ListTile)).height,
      greaterThanOrEqualTo(kMinTouchTarget),
    );
    expect(tester.takeException(), isNull);
  });
}
