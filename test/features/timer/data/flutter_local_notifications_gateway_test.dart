// Tests for [buildAndroidDetails].

import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/timer/domain/notification_constants.dart';
import 'package:studymates/features/timer/domain/timer_notification_plan.dart';
import 'package:studymates/features/timer/data/flutter_local_notifications_gateway.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show Importance, Priority;

void main() {
  group('buildAndroidDetails', () {
    test('running: chronometer on, when set, Pause+Stop actions', () {
      final plan = ShowRunning(
        title: 'Studying: BCS > English',
        body: 'Running',
        whenMs: 1000,
        actions: const [
          NotificationAction(id: 'pause', label: 'Pause'),
          NotificationAction(id: 'stop', label: 'Stop'),
        ],
      );
      final details = buildAndroidDetails(plan);
      expect(details.usesChronometer, isTrue);
      expect(details.showWhen, isTrue);
      expect(details.when, 1000);
      expect(details.ongoing, isTrue);
      expect(details.autoCancel, isFalse);
      expect(details.onlyAlertOnce, isTrue);
      expect(details.importance, Importance.low);
      expect(details.priority, Priority.low);
      expect(details.playSound, isFalse);
      expect(details.enableVibration, isFalse);
      expect(details.channelId, NotificationConstants.channelId);
      expect(details.channelName, NotificationConstants.channelName);
      expect(details.icon, kTimerNotificationIcon);
      final actions = details.actions!;
      expect(actions.length, 2);
      for (final a in actions) {
        expect(a.showsUserInterface, isFalse);
        expect(a.cancelNotification, isFalse);
      }
      final ids = actions.map((a) => a.id).toSet();
      expect(ids, containsAll(['pause', 'stop']));
    });

    test('paused: chronometer off, no when, Resume+Stop actions', () {
      final plan = ShowPaused(
        title: 'Studying: BCS > English',
        body: 'Paused · 01:10:00',
        actions: const [
          NotificationAction(id: 'resume', label: 'Resume'),
          NotificationAction(id: 'stop', label: 'Stop'),
        ],
      );
      final details = buildAndroidDetails(plan);
      expect(details.usesChronometer, isFalse);
      expect(details.showWhen, isFalse);
      expect(details.when, isNull);
      expect(details.ongoing, isTrue);
      expect(details.autoCancel, isFalse);
      final actions = details.actions!;
      expect(actions.length, 2);
      final ids = actions.map((a) => a.id).toSet();
      expect(ids, containsAll(['resume', 'stop']));
      for (final a in actions) {
        expect(a.showsUserInterface, isFalse);
        expect(a.cancelNotification, isFalse);
      }
    });

    test('cancel: no actions', () {
      final details = buildAndroidDetails(const CancelNotification());
      expect(details.actions, isEmpty);
    });
  });
}
