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

  test('keeps the timer notification icon through resource shrinking', () {
    // flutter_local_notifications resolves `ic_stat_timer` by name on the
    // Android side, so the release shrinker cannot see a reference. Without
    // this keep rule the drawable is stripped, `initialize`/`show` fail with
    // `invalid_icon`, and the timer notification never appears in release.
    final keep = File(
      'android/app/src/main/res/raw/keep.xml',
    ).readAsStringSync();
    expect(keep, contains(r'tools:keep="@drawable/ic_stat_timer"'));
    expect(
      File('android/app/src/main/res/drawable/ic_stat_timer.xml').existsSync(),
      isTrue,
    );
  });
}
