import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/timer/domain/timer_notification_action.dart';

void main() {
  group('fromActionId', () {
    test('pause', () {
      expect(fromActionId('pause'), TimerNotificationAction.pause);
    });
    test('resume', () {
      expect(fromActionId('resume'), TimerNotificationAction.resume);
    });
    test('stop', () {
      expect(fromActionId('stop'), TimerNotificationAction.stop);
    });
    test('null → null', () {
      expect(fromActionId(null), isNull);
    });
    test('empty → null', () {
      expect(fromActionId(''), isNull);
    });
    test('unknown → null', () {
      expect(fromActionId('unknown'), isNull);
    });
  });
}
