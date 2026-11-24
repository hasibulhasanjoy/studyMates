import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';

const NotificationPermissionStatus _deniedAndroid13 =
    NotificationPermissionStatus(
      granted: false,
      runtimePermissionApplies: true,
    );

const NotificationPermissionStatus _grantedAndroid13 =
    NotificationPermissionStatus(granted: true, runtimePermissionApplies: true);

const NotificationPermissionStatus _android12 = NotificationPermissionStatus(
  granted: false,
  runtimePermissionApplies: false,
);

Future<bool> _visible({
  required NotificationPermissionStatus permission,
  bool setting = true,
  bool asked = true,
  bool dismissed = false,
}) async {
  final container = ProviderContainer(
    overrides: [
      notificationPermissionProvider.overrideWith(
        (ref) => Stream.value(permission),
      ),
      showTimerNotificationProvider.overrideWith(
        (ref) => Stream.value(setting),
      ),
      notificationPermissionAskedProvider.overrideWith(
        (ref) => Stream.value(asked),
      ),
      notificationHintDismissedProvider.overrideWith(
        (ref) => Stream.value(dismissed),
      ),
    ],
  );
  addTearDown(container.dispose);

  container.listen(
    notificationHintShouldShowProvider,
    (_, __) {},
    fireImmediately: true,
  );
  await pumpEventQueue();
  return container.read(notificationHintShouldShowProvider);
}

void main() {
  group('notificationHintShouldShowProvider', () {
    test('shows when all five conditions hold', () async {
      expect(await _visible(permission: _deniedAndroid13), isTrue);
    });

    test('hidden when the setting is off', () async {
      expect(
        await _visible(permission: _deniedAndroid13, setting: false),
        isFalse,
      );
    });

    test('hidden after dismissal', () async {
      expect(
        await _visible(permission: _deniedAndroid13, dismissed: true),
        isFalse,
      );
    });

    test('hidden when permission is granted', () async {
      expect(await _visible(permission: _grantedAndroid13), isFalse);
    });

    test('hidden on Android 12 and below', () async {
      expect(await _visible(permission: _android12), isFalse);
    });

    test('hidden when the permission has not been asked yet', () async {
      expect(
        await _visible(permission: _deniedAndroid13, asked: false),
        isFalse,
      );
    });
  });
}
