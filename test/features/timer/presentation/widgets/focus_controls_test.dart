import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/timer/presentation/widgets/focus_controls.dart';

void main() {
  testWidgets('shows pause and resume and fires callbacks', (tester) async {
    var primaryCalls = 0;
    var stopCalls = 0;
    var paused = false;

    Future<void> pump() => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FocusControls(
            isPaused: paused,
            isBusy: false,
            onPrimary: () => primaryCalls++,
            onStop: () => stopCalls++,
          ),
        ),
      ),
    );

    await pump();
    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await tester.tap(find.text('Stop'));
    expect(primaryCalls, 1);
    expect(stopCalls, 1);

    paused = true;
    await pump();
    expect(find.text('Resume'), findsOneWidget);
  });

  testWidgets('controls are disabled while busy and meet size requirements', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FocusControls(
            isPaused: false,
            isBusy: true,
            onPrimary: () {},
            onStop: () {},
          ),
        ),
      ),
    );

    for (final label in ['Pause', 'Stop']) {
      final button = tester.widget<Widget>(find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate(
          (widget) => widget is FilledButton || widget is OutlinedButton,
        ),
      ));
      expect(button, isNotNull);
      final size = tester.getSize(find.byWidget(button));
      expect(size.height, greaterThanOrEqualTo(64));
      expect(size.width, greaterThanOrEqualTo(48));
    }
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed, isNull);
  });
}
