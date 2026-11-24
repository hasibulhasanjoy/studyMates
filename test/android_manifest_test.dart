import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the Android manifest requirements of T-18.
///
/// flutter_local_notifications' README requires its `ActionBroadcastReceiver`
/// between `<application>` tags for notification actions. The app is offline
/// only, so no INTERNET permission may appear. The T-18 design explicitly
/// does not use a foreground service.
void main() {
  late String manifest;

  setUpAll(() {
    manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
  });

  test('declares the notification action receiver as not exported', () {
    expect(
      manifest,
      contains(
        'com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver',
      ),
    );

    final receiver = RegExp(
      r'<receiver\b[^>]*ActionBroadcastReceiver[^>]*>',
      dotAll: true,
    ).firstMatch(manifest);
    expect(receiver, isNotNull, reason: 'receiver tag must exist');
    expect(receiver!.group(0), contains('android:exported="false"'));
  });

  test('does not request INTERNET', () {
    expect(
      manifest.toLowerCase(),
      isNot(contains('android.permission.internet')),
    );
  });

  test('does not use a foreground service', () {
    expect(manifest.toLowerCase(), isNot(contains('foreground_service')));
  });
}
