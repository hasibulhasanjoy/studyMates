/// Testable orchestration for notification actions (T-18).
///
/// The real background entry point (timer_notification_background.dart) only
/// builds platform dependencies and delegates here. This class has no plugin
/// calls and no top-level entry point, so it can be tested with in-memory
/// databases and fakes.
///
/// Order of operations for a known action: run the repository transition, call
/// the T-17 `sync` exactly once, then signal the UI isolate. Unknown action ids
/// do nothing (D11). No exception escapes (D5, D9).
library;

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/timer/data/timer_ui_signal.dart';
import 'package:studymates/features/timer/domain/timer_exceptions.dart';
import 'package:studymates/features/timer/domain/timer_notification_action.dart';
import 'package:studymates/features/timer/domain/timer_repository.dart';

/// Builds a repository whose `now` is the captured tap instant.
typedef TimerRepositoryFactory = TimerRepository Function(int Function() now);

/// The shared T-17 notification sync.
typedef TimerNotificationSync = Future<void> Function(AppDatabase db);

/// Receives human-readable diagnostics. Production passes `debugPrint`.
typedef DebugLogger = void Function(String message);

/// Executes one notification action from a background isolate.
final class NotificationActionRunner {
  NotificationActionRunner({
    required this.db,
    required this.repositoryFactory,
    required this.sync,
    required this.uiSignal,
    required this.clock,
    DebugLogger? logger,
  }) : _logger = logger ?? debugPrint;

  /// The connection opened by this isolate.
  final AppDatabase db;

  /// Builds a [TimerRepository] bound to the tap instant.
  final TimerRepositoryFactory repositoryFactory;

  /// T-17's `TimerNotificationService.sync`.
  final TimerNotificationSync sync;

  /// The cross-isolate "timer changed" signal.
  final TimerUiSignal uiSignal;

  /// The clock used when a caller does not pass the captured tap instant.
  final int Function() clock;
  final DebugLogger _logger;

  /// Applies [actionId] at [tappedAtMs] (the instant captured by the handler).
  ///
  /// When [tappedAtMs] is omitted the injected clock is read instead; the
  /// background handler always passes its captured instant (D4).
  ///
  /// An unknown or empty action id is ignored without touching the database.
  /// A transition rejected by the repository's state machine changes no data.
  /// Every other failure is logged and swallowed. `sync` and the UI signal
  /// always run afterwards for a known action, so a stale notification is
  /// repaired and the UI refreshes.
  Future<void> run(String actionId, [int? tappedAtMs]) async {
    final TimerNotificationAction? action = fromActionId(actionId);
    if (action == null) return;

    final int instant = tappedAtMs ?? clock();
    final TimerRepository repository = repositoryFactory(() => instant);

    try {
      switch (action) {
        case TimerNotificationAction.pause:
          await repository.pause();
        case TimerNotificationAction.resume:
          await repository.resume();
        case TimerNotificationAction.stop:
          await repository.stop(stopAtMs: instant);
      }
    } on InvalidTransitionException catch (error) {
      // Stale action (e.g. Pause while PAUSED, or no active session).
      _logger('NotificationActionRunner: ignored ${action.name}: $error');
    } on RepositoryException catch (error) {
      // State-machine validation rejected the transition (e.g. clock skew).
      _logger('NotificationActionRunner: rejected ${action.name}: $error');
    } catch (error, stackTrace) {
      // Unexpected failures (I/O, an invariant bug) must not escape; the
      // process may be killed the moment this handler returns.
      _logger(
        'NotificationActionRunner: unexpected ${action.name} failure: '
        '$error\n$stackTrace',
      );
    }

    try {
      await sync(db);
    } catch (error, stackTrace) {
      // `sync` already swallows its own errors; this is a second safety net.
      _logger('NotificationActionRunner: sync failed: $error\n$stackTrace');
    }

    try {
      await uiSignal.notifyUiIsolate();
    } catch (error) {
      // Best effort; a missing UI isolate is normal.
      _logger('NotificationActionRunner: UI signal failed: $error');
    }
  }
}
