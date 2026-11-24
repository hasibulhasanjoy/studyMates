import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';

import '../../../../utils/fake_notification_gateway.dart';

const NotificationPermissionStatus _deniedAndroid13 =
    NotificationPermissionStatus(
      granted: false,
      runtimePermissionApplies: true,
    );

const NotificationPermissionStatus _grantedAndroid13 =
    NotificationPermissionStatus(granted: true, runtimePermissionApplies: true);

const NotificationPermissionStatus _grantedAndroid12 =
    NotificationPermissionStatus(
      granted: false,
      runtimePermissionApplies: false,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late SettingsRepositoryImpl settings;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.customStatement('PRAGMA foreign_keys = ON');
    settings = SettingsRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('notificationPermissionProvider', () {
    test('initial state comes from the gateway', () async {
      final gateway = FakeNotificationGateway(permission: _deniedAndroid13);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          notificationGatewayProvider.overrideWithValue(gateway),
        ],
      );
      addTearDown(container.dispose);

      container.listen(notificationPermissionProvider, (_, __) {});
      await pumpEventQueue();
      final status = container
          .read(notificationPermissionProvider)
          .requireValue;

      expect(status.granted, isFalse);
      expect(status.runtimePermissionApplies, isTrue);
    });

    test('refresh picks up a changed permission', () async {
      final gateway = FakeNotificationGateway(permission: _deniedAndroid13);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          notificationGatewayProvider.overrideWithValue(gateway),
        ],
      );
      addTearDown(container.dispose);

      container.listen(notificationPermissionProvider, (_, __) {});
      await pumpEventQueue();

      gateway.setPermission(_grantedAndroid13);
      container.invalidate(notificationPermissionProvider);
      await pumpEventQueue();
      final status = container
          .read(notificationPermissionProvider)
          .requireValue;

      expect(status.granted, isTrue);
    });
  });

  group('NotificationPermissionRequester.requestIfFirstLaunch', () {
    test('requests once and records the flag', () async {
      final gateway = FakeNotificationGateway(permission: _deniedAndroid13);
      final requester = NotificationPermissionRequester(
        gateway: gateway,
        db: db,
      );

      await requester.requestIfFirstLaunch();

      expect(gateway.requestPermissionCount, 1);
      expect(await settings.getNotificationPermissionAsked(), isTrue);
    });

    test('a second call does not request again', () async {
      final gateway = FakeNotificationGateway(permission: _deniedAndroid13);
      final requester = NotificationPermissionRequester(
        gateway: gateway,
        db: db,
      );

      await requester.requestIfFirstLaunch();
      await requester.requestIfFirstLaunch();

      expect(gateway.requestPermissionCount, 1);
    });

    test(
      'does not request when the runtime permission does not apply',
      () async {
        final gateway = FakeNotificationGateway(permission: _grantedAndroid12);
        final requester = NotificationPermissionRequester(
          gateway: gateway,
          db: db,
        );

        await requester.requestIfFirstLaunch();

        expect(gateway.requestPermissionCount, 0);
        expect(await settings.getNotificationPermissionAsked(), isFalse);
      },
    );

    test('records the flag even when the user denies', () async {
      final gateway = FakeNotificationGateway(permission: _deniedAndroid13);
      final requester = NotificationPermissionRequester(
        gateway: gateway,
        db: db,
      );

      await requester.requestIfFirstLaunch();

      expect(await settings.getNotificationPermissionAsked(), isTrue);
      // A denial never changes the stored setting.
      expect(await settings.getShowTimerNotification(), isTrue);
    });

    test(
      'skips the request when already granted but still sets the flag',
      () async {
        final gateway = FakeNotificationGateway(permission: _grantedAndroid13);
        final requester = NotificationPermissionRequester(
          gateway: gateway,
          db: db,
        );

        await requester.requestIfFirstLaunch();

        expect(gateway.requestPermissionCount, 0);
        expect(await settings.getNotificationPermissionAsked(), isTrue);
      },
    );

    test('does nothing when the flag is already set', () async {
      await settings.setNotificationPermissionAsked(true);
      final gateway = FakeNotificationGateway(permission: _deniedAndroid13);
      final requester = NotificationPermissionRequester(
        gateway: gateway,
        db: db,
      );

      await requester.requestIfFirstLaunch();

      expect(gateway.requestPermissionCount, 0);
    });
  });
}
