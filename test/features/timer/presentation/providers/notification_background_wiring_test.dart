import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/timer/data/flutter_local_notifications_gateway.dart';
import 'package:studymates/features/timer/data/timer_notification_background.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';

void main() {
  test('gateway registers the top-level background action handler', () {
    final gateway = buildNotificationGateway();
    expect(gateway, isA<FlutterLocalNotificationsGateway>());
    expect(
      (gateway as FlutterLocalNotificationsGateway)
          .onDidReceiveBackgroundNotificationResponse,
      same(notificationTapBackground),
    );
  });

  test('provider uses the wired gateway', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final gateway = container.read(notificationGatewayProvider);
    expect(
      (gateway as FlutterLocalNotificationsGateway)
          .onDidReceiveBackgroundNotificationResponse,
      same(notificationTapBackground),
    );
  });
}
