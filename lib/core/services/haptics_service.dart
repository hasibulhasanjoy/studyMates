import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract interface class HapticsService {
  Future<void> light();

  Future<void> medium();
}

final class PlatformHapticsService implements HapticsService {
  const PlatformHapticsService();

  @override
  Future<void> light() => HapticFeedback.lightImpact();

  @override
  Future<void> medium() => HapticFeedback.mediumImpact();
}

final hapticsServiceProvider = Provider<HapticsService>(
  (ref) => const PlatformHapticsService(),
);
