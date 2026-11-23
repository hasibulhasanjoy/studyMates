import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

abstract interface class WakelockService {
  Future<void> enable();

  Future<void> disable();
}

final class PlatformWakelockService implements WakelockService {
  const PlatformWakelockService();

  @override
  Future<void> enable() => WakelockPlus.enable();

  @override
  Future<void> disable() => WakelockPlus.disable();
}

final wakelockServiceProvider = Provider<WakelockService>(
  (ref) => const PlatformWakelockService(),
);
