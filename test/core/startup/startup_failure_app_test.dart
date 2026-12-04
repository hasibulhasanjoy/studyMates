import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/core/startup/startup_failure_app.dart';
import 'package:studymate/core/widgets/empty_state_copy.dart';

void main() {
  testWidgets('shows one calm message and closes the app', (tester) async {
    bool closed = false;
    await tester.pumpWidget(StartupFailureApp(onClose: () => closed = true));

    expect(find.text(EmptyStateCopy.startupFailureTitle), findsOneWidget);
    expect(find.text(EmptyStateCopy.startupFailure), findsOneWidget);
    expect(find.text(EmptyStateCopy.closeApp), findsOneWidget);

    await tester.tap(find.text(EmptyStateCopy.closeApp));
    await tester.pump();

    expect(closed, isTrue);
  });

  testWidgets('never leaks technical detail', (tester) async {
    await tester.pumpWidget(StartupFailureApp(onClose: () {}));

    final String visible = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text text) => text.data ?? '')
        .join(' ')
        .toLowerCase();

    for (final String forbidden in <String>[
      'sql',
      'sqlite',
      'drift',
      'exception',
      'pragma',
      'user_version',
      'database',
      'error',
    ]) {
      expect(
        visible.contains(forbidden),
        isFalse,
        reason: 'the screen must not mention "$forbidden"',
      );
    }
  });
}
