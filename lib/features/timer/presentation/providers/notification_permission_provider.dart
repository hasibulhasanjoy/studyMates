/// Permission state for the timer notification.
///
/// Exposed as a Riverpod provider so the Settings switch (T-34) and the
/// one-time hint card can both read it. Re-checked on `AppLifecycleState.resumed`
/// because Android only reports a fresh answer after the user returns from
/// system settings.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/lifecycle/app_lifecycle_provider.dart';
import 'package:studymates/features/settings/data/notification_flag_reader.dart'
    as flag_reader;
import 'package:studymates/features/settings/data/settings_repository_impl.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/flutter_local_notifications_gateway.dart';
import 'package:studymates/features/timer/data/timer_notification_background.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';

/// Builds a [NotificationGateway] from the app database.
///
/// The real implementation lives in `data/flutter_local_notifications_gateway.dart`;
/// tests override [notificationGatewayProvider] with a fake.
NotificationGateway buildNotificationGateway() {
  return FlutterLocalNotificationsGateway(
    onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
  );
}

/// The gateway provider. Override in tests with a fake.
final notificationGatewayProvider = Provider<NotificationGateway>(
  (ref) => buildNotificationGateway(),
);

/// The current notification permission state.
///
/// Re-checks on resume. Loading state means "unknown" (first launch before
/// the platform has answered).
final notificationPermissionProvider =
    StreamProvider<NotificationPermissionStatus>((ref) {
      final gateway = ref.watch(notificationGatewayProvider);
      final controller = StreamController<NotificationPermissionStatus>();

      Future<void> emit() async {
        try {
          final status = await gateway.getPermissionStatus();
          if (!controller.isClosed) controller.add(status);
        } catch (_) {
          // A permission query failure must not break the app or the stream.
        }
      }

      emit();

      ref.listen(appLifecycleProvider, (_, state) {
        if (state == AppLifecycleState.resumed) {
          emit();
        }
      });

      ref.onDispose(controller.close);

      return controller.stream;
    });

/// Whether the one-time hint card should be visible on Today.
///
/// Shows only when ALL of these hold: the Android 13+ runtime permission
/// applies, it is denied, it has been asked once already, the
/// `show_timer_notification` setting is on, and the hint was not dismissed.
final notificationHintShouldShowProvider = Provider<bool>((ref) {
  final permission = ref.watch(notificationPermissionProvider);
  final setting = ref.watch(showTimerNotificationProvider);
  final asked = ref.watch(notificationPermissionAskedProvider);
  final dismissed = ref.watch(notificationHintDismissedProvider);

  if (!permission.hasValue ||
      !setting.hasValue ||
      !asked.hasValue ||
      !dismissed.hasValue) {
    return false;
  }

  final NotificationPermissionStatus status = permission.requireValue;
  return status.runtimePermissionApplies &&
      !status.granted &&
      asked.requireValue &&
      setting.requireValue &&
      !dismissed.requireValue;
});

/// Requests the Android 13+ `POST_NOTIFICATIONS` runtime permission exactly
/// once, on the first launch, and records that it was asked.
class NotificationPermissionRequester {
  NotificationPermissionRequester({
    required NotificationGateway gateway,
    required AppDatabase db,
  }) : this._(gateway, db);

  NotificationPermissionRequester._(this._gateway, this._db);

  final NotificationGateway _gateway;
  final AppDatabase _db;

  /// Runs at most once per launch.
  ///
  /// Does nothing when the runtime permission does not apply (Android 12 and
  /// below) or when the stored `notification_permission_asked` flag is already
  /// true. Otherwise it requests the permission (unless already granted) and
  /// records the flag whatever the answer was. A denial never changes
  /// `show_timer_notification` and never affects tracking.
  Future<void> requestIfFirstLaunch() async {
    final NotificationPermissionStatus status;
    try {
      status = await _gateway.getPermissionStatus();
    } catch (_) {
      return;
    }
    if (!status.runtimePermissionApplies) return;

    final bool asked = await flag_reader.readNotificationPermissionAskedOnce(
      _db,
    );
    if (asked) return;

    if (!status.granted) {
      try {
        await _gateway.requestPermission();
      } catch (_) {
        // The user may have dismissed the dialog; treat it as not granted.
      }
    }

    await SettingsRepositoryImpl(_db).setNotificationPermissionAsked(true);
  }
}

/// Builds the requester for the current database and gateway.
final notificationPermissionRequesterProvider =
    Provider<NotificationPermissionRequester>((ref) {
      return NotificationPermissionRequester(
        gateway: ref.watch(notificationGatewayProvider),
        db: ref.watch(appDatabaseProvider),
      );
    });
