@Timeout(Duration(seconds: 20))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/settings/presentation/widgets/notification_switch_tile.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';

const NotificationPermissionStatus android12 = NotificationPermissionStatus(
  granted: true,
  runtimePermissionApplies: false,
);
const NotificationPermissionStatus granted = NotificationPermissionStatus(
  granted: true,
  runtimePermissionApplies: true,
);
const NotificationPermissionStatus denied = NotificationPermissionStatus(
  granted: false,
  runtimePermissionApplies: true,
);

Future<void> pumpTile(
  WidgetTester tester, {
  required bool value,
  required NotificationPermissionStatus? permission,
  required ValueChanged<bool> onChanged,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Scaffold(
        body: NotificationSwitchTile(
          value: value,
          permission: permission,
          onChanged: onChanged,
        ),
      ),
    ),
  );
}

SwitchListTile tile(WidgetTester tester) {
  return tester.widget<SwitchListTile>(find.byType(SwitchListTile));
}

void main() {
  testWidgets('Android 12 and below: enabled, normal subtitle', (
    WidgetTester tester,
  ) async {
    await pumpTile(
      tester,
      value: true,
      permission: android12,
      onChanged: (_) {},
    );

    expect(tile(tester).onChanged, isNotNull);
    expect(tile(tester).value, isTrue);
    expect(find.text(NotificationSwitchTile.normalSubtitle), findsOneWidget);
  });

  testWidgets('granted: enabled, normal subtitle', (WidgetTester tester) async {
    await pumpTile(
      tester,
      value: false,
      permission: granted,
      onChanged: (_) {},
    );

    expect(tile(tester).onChanged, isNotNull);
    expect(tile(tester).value, isFalse);
    expect(find.text(NotificationSwitchTile.normalSubtitle), findsOneWidget);
  });

  testWidgets('Android 12: tapping reports the opposite value', (
    WidgetTester tester,
  ) async {
    final List<bool> changes = <bool>[];
    await pumpTile(
      tester,
      value: true,
      permission: android12,
      onChanged: changes.add,
    );

    await tester.tap(find.text('Show timer notification'));
    await tester.pump();

    expect(changes, <bool>[false]);
  });

  testWidgets('granted: tapping reports the opposite value', (
    WidgetTester tester,
  ) async {
    final List<bool> changes = <bool>[];
    await pumpTile(
      tester,
      value: false,
      permission: granted,
      onChanged: changes.add,
    );

    await tester.tap(find.text('Show timer notification'));
    await tester.pump();

    expect(changes, <bool>[true]);
  });

  testWidgets('denied with stored on: disabled, still on, shows the hint', (
    WidgetTester tester,
  ) async {
    final List<bool> changes = <bool>[];
    await pumpTile(
      tester,
      value: true,
      permission: denied,
      onChanged: changes.add,
    );

    expect(tile(tester).value, isTrue);
    expect(tile(tester).onChanged, isNull);
    expect(find.text(NotificationSwitchTile.deniedSubtitle), findsOneWidget);
    expect(find.text(NotificationSwitchTile.normalSubtitle), findsNothing);

    await tester.tap(find.text('Show timer notification'));
    await tester.pump();
    expect(changes, isEmpty);
  });

  testWidgets('denied with stored off: disabled, still off, shows the hint', (
    WidgetTester tester,
  ) async {
    final List<bool> changes = <bool>[];
    await pumpTile(
      tester,
      value: false,
      permission: denied,
      onChanged: changes.add,
    );

    expect(tile(tester).value, isFalse);
    expect(tile(tester).onChanged, isNull);
    expect(find.text(NotificationSwitchTile.deniedSubtitle), findsOneWidget);

    await tester.tap(find.text('Show timer notification'));
    await tester.pump();
    expect(changes, isEmpty);
  });

  testWidgets('permission changing from denied to granted re-enables the row', (
    WidgetTester tester,
  ) async {
    await pumpTile(tester, value: true, permission: denied, onChanged: (_) {});
    expect(tile(tester).onChanged, isNull);

    await pumpTile(tester, value: true, permission: granted, onChanged: (_) {});
    expect(tile(tester).onChanged, isNotNull);
    expect(find.text(NotificationSwitchTile.normalSubtitle), findsOneWidget);
    expect(find.text(NotificationSwitchTile.deniedSubtitle), findsNothing);
  });

  testWidgets('unknown permission keeps the row enabled', (
    WidgetTester tester,
  ) async {
    await pumpTile(tester, value: true, permission: null, onChanged: (_) {});

    expect(tile(tester).onChanged, isNotNull);
    expect(find.text(NotificationSwitchTile.normalSubtitle), findsOneWidget);
  });
}
