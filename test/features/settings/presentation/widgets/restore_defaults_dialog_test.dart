@Timeout(Duration(seconds: 20))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/settings/presentation/widgets/restore_defaults_dialog.dart';

void main() {
  late bool? result;

  Future<void> openDialog(
    WidgetTester tester, {
    required bool dayStartDiffers,
  }) async {
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showRestoreDefaultsDialog(
                  context,
                  dayStartDiffers: dayStartDiffers,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'shows every default line and the regroup line when day start differs',
    (WidgetTester tester) async {
      await openDialog(tester, dayStartDiffers: true);

      expect(find.text(RestoreDefaultsDialog.title), findsOneWidget);
      expect(find.text(RestoreDefaultsDialog.intro), findsOneWidget);
      for (final String line in RestoreDefaultsDialog.summaryLines) {
        expect(find.text(line), findsOneWidget, reason: line);
      }
      expect(find.text(RestoreDefaultsDialog.regroupLine), findsOneWidget);
      expect(find.text(RestoreDefaultsDialog.footer), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Restore'), findsOneWidget);
    },
  );

  testWidgets('hides the regroup line when day start is already 12:00 AM', (
    WidgetTester tester,
  ) async {
    await openDialog(tester, dayStartDiffers: false);

    expect(find.text(RestoreDefaultsDialog.regroupLine), findsNothing);
    expect(find.text(RestoreDefaultsDialog.footer), findsOneWidget);
  });

  testWidgets('the summary reads the exact default copy', (
    WidgetTester tester,
  ) async {
    await openDialog(tester, dayStartDiffers: false);

    expect(RestoreDefaultsDialog.summaryLines, <String>[
      'Day starts at 12:00 AM',
      'Theme: System',
      'Keep screen on: On',
      'Show timer notification: On',
      'Unfinished session limit: 8 hours',
      'Auto-stop: Off',
      'Minimum session length: 60 seconds',
    ]);
  });

  testWidgets('Cancel returns false', (WidgetTester tester) async {
    await openDialog(tester, dayStartDiffers: true);
    await tester.tap(find.byKey(const Key('restore_defaults_cancel')));
    await tester.pumpAndSettle();

    expect(result, isFalse);
    expect(find.byKey(const Key('restore_defaults_dialog')), findsNothing);
  });

  testWidgets('Restore returns true', (WidgetTester tester) async {
    await openDialog(tester, dayStartDiffers: true);
    await tester.tap(find.byKey(const Key('restore_defaults_confirm')));
    await tester.pumpAndSettle();

    expect(result, isTrue);
    expect(find.byKey(const Key('restore_defaults_dialog')), findsNothing);
  });
}
