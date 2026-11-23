import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/services/haptics_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('forwards light and medium impacts to the platform channel', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call);
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    const service = PlatformHapticsService();
    await service.light();
    await service.medium();

    expect(calls.map((call) => call.method), [
      'HapticFeedback.vibrate',
      'HapticFeedback.vibrate',
    ]);
    expect(calls.map((call) => call.arguments), [
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.mediumImpact',
    ]);
  });
}
