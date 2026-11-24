import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';
import 'package:studymates/features/timer/presentation/widgets/notification_permission_hint.dart';

import '../../../../utils/fake_notification_gateway.dart';

const NotificationPermissionStatus _deniedAndroid13 =
    NotificationPermissionStatus(
      granted: false,
      runtimePermissionApplies: true,
    );

const NotificationPermissionStatus _grantedAndroid13 =
    NotificationPermissionStatus(granted: true, runtimePermissionApplies: true);

void main() {
  late AppDatabase db;
  late SettingsRepositoryImpl settings;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.customStatement('PRAGMA foreign_keys = ON');
    settings = SettingsRepositoryImpl(db);
    await settings.setShowTimerNotification(true);
    await settings.setNotificationPermissionAsked(true);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpHint(
    WidgetTester tester,
    NotificationPermissionStatus permission,
  ) async {
    final gateway = FakeNotificationGateway(permission: permission);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          notificationGatewayProvider.overrideWithValue(gateway),
        ],
        child: const MaterialApp(
          home: Scaffold(body: NotificationPermissionHint()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('shows the copy when denied, and Got it persists dismissal', (
    WidgetTester tester,
  ) async {
    await pumpHint(tester, _deniedAndroid13);

    expect(find.text('Enable notifications'), findsOneWidget);
    expect(
      find.text(
        'Allow notifications for StudyMates in system settings to see the '
        'timer in your notification bar.',
      ),
      findsOneWidget,
    );
    expect(await settings.getNotificationHintDismissed(), isFalse);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    expect(find.text('Enable notifications'), findsNothing);
    expect(await settings.getNotificationHintDismissed(), isTrue);

    await unmount(tester);
  });

  testWidgets('renders nothing when permission is granted', (
    WidgetTester tester,
  ) async {
    await pumpHint(tester, _grantedAndroid13);

    expect(find.text('Enable notifications'), findsNothing);
    expect(find.text('Got it'), findsNothing);

    await unmount(tester);
  });
}
