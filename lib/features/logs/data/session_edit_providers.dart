import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/logs/data/session_edit_repository_impl.dart';
import 'package:studymates/features/logs/domain/session_edit_repository.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';

/// Session edit repository wiring (ticket T-20).
///
/// Built from the app database and the shared injected clock, following the
/// T-08 provider pattern. Tests override [appDatabaseProvider] and
/// [clockProvider].
final Provider<SessionEditRepository> sessionEditRepositoryProvider =
    Provider<SessionEditRepository>((ref) {
  final AppDatabase db = ref.watch(appDatabaseProvider);
  final Clock clock = ref.watch(clockProvider);
  return DriftSessionEditRepository(db, clock);
});
