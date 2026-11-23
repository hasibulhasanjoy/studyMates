import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/services/wakelock_service.dart';

class _FakeWakelockService implements WakelockService {
  int enableCalls = 0;
  int disableCalls = 0;

  @override
  Future<void> enable() async {
    enableCalls++;
  }

  @override
  Future<void> disable() async {
    disableCalls++;
  }
}

void main() {
  test('wakelock service interface supports enable and disable', () async {
    final service = _FakeWakelockService();

    await service.enable();
    await service.disable();

    expect(service.enableCalls, 1);
    expect(service.disableCalls, 1);
  });
}
