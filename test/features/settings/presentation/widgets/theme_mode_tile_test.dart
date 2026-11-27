@Timeout(Duration(seconds: 20))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/settings/presentation/widgets/theme_mode_tile.dart';

Future<void> pumpTile(
  WidgetTester tester, {
  required ThemeMode mode,
  required ValueChanged<ThemeMode> onChanged,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Scaffold(
        body: ThemeModeTile(mode: mode, onChanged: onChanged),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the current mode as selected', (
    WidgetTester tester,
  ) async {
    await pumpTile(tester, mode: ThemeMode.system, onChanged: (_) {});

    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);

    final SegmentedButton<ThemeMode> button = tester
        .widget<SegmentedButton<ThemeMode>>(
          find.byType(SegmentedButton<ThemeMode>),
        );
    expect(button.selected, <ThemeMode>{ThemeMode.system});
  });

  testWidgets('tapping Dark reports the new mode', (WidgetTester tester) async {
    final List<ThemeMode> changes = <ThemeMode>[];
    await pumpTile(tester, mode: ThemeMode.system, onChanged: changes.add);

    await tester.tap(find.text('Dark'));
    await tester.pump();

    expect(changes, <ThemeMode>[ThemeMode.dark]);
  });

  testWidgets('a changed mode is reflected on rebuild', (
    WidgetTester tester,
  ) async {
    await pumpTile(tester, mode: ThemeMode.system, onChanged: (_) {});
    await pumpTile(tester, mode: ThemeMode.dark, onChanged: (_) {});

    final SegmentedButton<ThemeMode> button = tester
        .widget<SegmentedButton<ThemeMode>>(
          find.byType(SegmentedButton<ThemeMode>),
        );
    expect(button.selected, <ThemeMode>{ThemeMode.dark});
  });

  testWidgets('keeps a 48 dp touch target', (WidgetTester tester) async {
    await pumpTile(tester, mode: ThemeMode.system, onChanged: (_) {});

    final Size size = tester.getSize(
      find.byKey(const Key('theme_mode_segmented_button')),
    );
    expect(size.height, greaterThanOrEqualTo(kMinTouchTarget));
    expect(tester.takeException(), isNull);
  });
}
