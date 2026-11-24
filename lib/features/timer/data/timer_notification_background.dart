/// Background entry point for timer notification actions (T-18).
///
/// This file is the only place that wires plugin registration, the database
/// file and the action runner together for the background isolate. The entry
/// point is top-level and exported to the plugin; everything it does is
/// awaited because Android may kill the process as soon as the callback
/// returns.
library;

import 'dart:io';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show NotificationResponse, NotificationResponseType;

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/db/database_location.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/timer/data/drift_timer_repository.dart';
import 'package:studymates/features/timer/data/flutter_local_notifications_gateway.dart';
import 'package:studymates/features/timer/data/notification_action_runner.dart';
import 'package:studymates/features/timer/data/timer_notification_service.dart';
import 'package:studymates/features/timer/data/timer_ui_signal.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/domain/timer_notification_action.dart';

/// Logs one line; production uses [debugPrint] (D9).
typedef BackgroundLogger = void Function(String message);

/// Resolves the database file the UI isolate uses.
Future<File> backgroundDatabaseFile() => resolveDatabaseFile();

/// Opens a plain connection to [file] in the current (background) isolate.
AppDatabase openBackgroundDatabase(File file) =>
    AppDatabase(openBackgroundExecutor(file));

/// Creates and initialises the real gateway for the background isolate.
///
/// No background callback is passed: this isolate exists only to service one
/// action and must not register itself as the action dispatcher.
Future<NotificationGateway> initializeBackgroundNotificationGateway() async {
  final gateway = FlutterLocalNotificationsGateway();
  await gateway.initialize(onEvent: (_) {});
  return gateway;
}

/// Platform seams of [handleBackgroundNotificationAction].
///
/// Production uses the defaults; tests replace every I/O edge with a fake.
class BackgroundDeps {
  BackgroundDeps({
    int Function()? clock,
    void Function()? ensurePlugins,
    Future<File> Function()? resolveDbFile,
    AppDatabase Function(File file)? openDatabase,
    Future<NotificationGateway> Function()? initializeGateway,
    TimerUiSignal? uiSignal,
    BackgroundLogger? log,
  }) : clock = clock ?? systemClock,
       ensurePlugins = ensurePlugins ?? DartPluginRegistrant.ensureInitialized,
       resolveDbFile = resolveDbFile ?? backgroundDatabaseFile,
       openDatabase = openDatabase ?? openBackgroundDatabase,
       initializeGateway =
           initializeGateway ?? initializeBackgroundNotificationGateway,
       uiSignal = uiSignal ?? const IsolateTimerUiSignal(),
       log = log ?? debugPrint;

  /// Read exactly once, at the very start of the handler (D4).
  final int Function() clock;

  /// Registers the plugins of this isolate (shared_preferences, path_provider).
  final void Function() ensurePlugins;

  /// Resolves the main database file; must never create it.
  final Future<File> Function() resolveDbFile;

  /// Opens the background connection.
  final AppDatabase Function(File file) openDatabase;

  /// Initialises the notification plugin in this isolate.
  final Future<NotificationGateway> Function() initializeGateway;

  /// Signals the UI isolate after the action.
  final TimerUiSignal uiSignal;

  /// Diagnostics only.
  final BackgroundLogger log;
}

/// Handles one plugin response in the background isolate.
///
/// Ignored when the response is not an action button or the action id is
/// unknown/empty (D11); the database file is not even resolved in that case.
/// Otherwise: capture the tap instant, ensure plugins, check that the database
/// exists (never create it), open it, initialise the plugin, run the action
/// through T-17's `sync`, signal the UI and always close the connection.
/// Never throws.
Future<void> handleBackgroundNotificationAction(
  NotificationResponse response,
  BackgroundDeps deps,
) async {
  AppDatabase? opened;
  try {
    if (response.notificationResponseType !=
        NotificationResponseType.selectedNotificationAction) {
      return;
    }
    final String? actionId = response.actionId;
    if (actionId == null ||
        actionId.isEmpty ||
        fromActionId(actionId) == null) {
      return;
    }

    // D4: the tap instant is captured before any I/O.
    final int tappedAtMs = deps.clock();
    deps.ensurePlugins();

    final File file = await deps.resolveDbFile();
    if (!await file.exists()) {
      // Never create a database from the background: a missing file means
      // the app was never set up (or storage is unavailable).
      deps.log('TimerNotificationBackground: database missing, ignored');
      return;
    }

    opened = deps.openDatabase(file);
    final AppDatabase db = opened;

    final NotificationGateway gateway;
    try {
      gateway = await deps.initializeGateway();
    } catch (error, stackTrace) {
      deps.log(
        'TimerNotificationBackground: plugin init failed: $error\n$stackTrace',
      );
      return;
    }

    final service = TimerNotificationService(
      gateway: gateway,
      now: () => tappedAtMs,
    );
    final runner = NotificationActionRunner(
      db: db,
      repositoryFactory: (int Function() now) =>
          DriftTimerRepository(db, SettingsRepositoryImpl(db), now),
      sync: service.sync,
      uiSignal: deps.uiSignal,
      clock: () => tappedAtMs,
      logger: deps.log,
    );
    await runner.run(actionId, tappedAtMs);
  } catch (error, stackTrace) {
    // Whatever happened (missing file, locked database, plugin gap), the
    // callback must return normally.
    deps.log('TimerNotificationBackground: action failed: $error\n$stackTrace');
  } finally {
    final AppDatabase? database = opened;
    if (database != null) {
      try {
        await database.close();
      } catch (error) {
        deps.log('TimerNotificationBackground: close failed: $error');
      }
    }
  }
}

/// Plugin entry point. Must stay top-level and retain the vm:entry-point
/// pragma: release builds tree-shake otherwise unreferenced callbacks.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  try {
    await handleBackgroundNotificationAction(response, BackgroundDeps());
  } catch (error, stackTrace) {
    // The last line of defence: the plugin must never see an exception.
    debugPrint(
      'TimerNotificationBackground: unhandled failure: $error\n$stackTrace',
    );
  }
}
