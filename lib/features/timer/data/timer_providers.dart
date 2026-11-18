import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';

/// System clock provider; override in tests with a deterministic clock.
final clockProvider = Provider<Clock>((_) => systemClock);

/// Timer repository wiring. `activeSessionProvider`/`elapsedProvider` are T-12.
final timerRepositoryProvider = Provider<TimerRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final settings = ref.watch(settingsRepositoryProvider);
  final clock = ref.watch(clockProvider);
  return DriftTimerRepository(db, settings, clock);
});
