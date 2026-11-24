/// Coordinates the timer notification with the UI isolate.
///
/// Owns the [TimerNotificationService] and the [NotificationGateway], and
/// re-syncs whenever the active session, the setting or the permission state
/// changes. It also routes notification button presses and taps.
///
/// The background isolate (T-18) calls [TimerNotificationService.sync]
/// directly with its own database connection, so this provider is the UI
/// isolate's copy only.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/lifecycle/app_lifecycle_provider.dart';
import 'package:studymates/core/router/app_router.dart';
import 'package:studymates/core/router/app_routes.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_notification_actions.dart';
import 'package:studymates/features/timer/data/timer_notification_service.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/domain/notification_constants.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/domain/tap_destination.dart';
import 'package:studymates/features/timer/domain/timer_notification_action.dart';
import 'package:studymates/features/timer/presentation/providers/notification_permission_provider.dart';
import 'package:studymates/features/timer/presentation/timer_providers.dart';

/// Builds the [TimerNotificationService] from the gateway and a clock.
TimerNotificationService buildTimerNotificationService(
  NotificationGateway gateway, {
  int Function()? now,
}) => TimerNotificationService(gateway: gateway, now: now);

/// The service instance for the UI isolate. Override in tests.
final timerNotificationServiceProvider = Provider<TimerNotificationService>((
  ref,
) {
  final gateway = ref.watch(notificationGatewayProvider);
  final clock = ref.watch(clockProvider);
  return buildTimerNotificationService(gateway, now: clock);
});

/// Navigates to [destination] for a notification content tap.
typedef NotificationTapNavigation = void Function(TapDestination destination);

/// The navigation used by a notification tap.
///
/// Kept as a provider so coordinator tests can observe the destination without
/// building the real router. Production uses the app's single [GoRouter].
final notificationTapNavigationProvider = Provider<NotificationTapNavigation>((
  ref,
) {
  return (TapDestination destination) {
    final router = ref.read(routerProvider);
    final String target = destination == TapDestination.focus
        ? AppRoutes.focus
        : AppRoutes.today;
    // Never stack a duplicate Focus route on top of itself.
    if (router.routerDelegate.currentConfiguration.uri.path == target) return;
    router.go(target);
  };
});

/// Re-syncs the notification whenever the active session, the setting, the
/// permission state or the app lifecycle changes.
///
/// Listens for the whole lifetime of the app (not `autoDispose`) so a state
/// change while the app is in the background still triggers a sync.
final timerNotificationCoordinatorProvider = Provider<void>((ref) {
  final service = ref.watch(timerNotificationServiceProvider);
  final gateway = ref.watch(notificationGatewayProvider);
  final db = ref.watch(appDatabaseProvider);
  final clock = ref.watch(clockProvider);
  final navigate = ref.watch(notificationTapNavigationProvider);
  final requester = ref.watch(notificationPermissionRequesterProvider);
  final actions = TimerNotificationActions(service: service, now: clock);

  Future<void> handleEvent(NotificationEvent event) async {
    final String? actionId = event.actionId;
    if (actionId != null) {
      // An empty or unknown action id is not a button we own: do nothing.
      if (actionId.isEmpty) return;
      final TimerNotificationAction? action = fromActionId(actionId);
      if (action == null) return;
      try {
        await actions.dispatch(action, db);
      } catch (_) {
        // A button press must never crash the UI isolate.
      }
      return;
    }

    // A content tap. Only our own payload is treated as a timer notification.
    final String? payload = event.payload;
    if (payload != null && payload != NotificationConstants.payloadOpenTimer) {
      return;
    }

    final bool hasActiveSession = await ref
        .read(timerRepositoryProvider)
        .watchActiveSession()
        .first
        .then((session) => session != null)
        .catchError((_) => false);
    navigate(decideTapDestination(hasActiveSession: hasActiveSession));
  }

  Future<void> initialize() async {
    try {
      await gateway.initialize(
        onEvent: (event) => unawaited(handleEvent(event)),
      );
    } catch (_) {
      // A missing notification plugin must not break the app.
    }

    // TODO(T-18): register the top-level background action handler here.

    try {
      final NotificationEvent? launchEvent = await gateway.getLaunchEvent();
      if (launchEvent != null) {
        await handleEvent(launchEvent);
      }
    } catch (_) {
      // A launch-event failure must not break startup.
    }

    await service.sync(db);
  }

  // Every sync waits for initialization so the channel exists before the
  // first `show`. Initialization itself performs the first sync.
  final Future<void> ready = initialize();
  void syncAfterReady() {
    unawaited(ready.then((_) => service.sync(db)));
  }

  ref.listen(activeSessionProvider, (_, __) => syncAfterReady());
  ref.listen(showTimerNotificationProvider, (_, __) => syncAfterReady());
  ref.listen(notificationPermissionProvider, (_, __) => syncAfterReady());

  ref.listen(appLifecycleProvider, (_, AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Refresh the permission state first; `sync` re-reads it anyway, but the
    // Settings switch (T-34) and the hint card read the provider.
    ref.invalidate(notificationPermissionProvider);
    syncAfterReady();
  });

  // First-launch permission request, after the first frame so the platform
  // dialog cannot block startup.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await ready;
    try {
      await requester.requestIfFirstLaunch();
    } catch (_) {
      // Denying or failing the request must not affect tracking.
    }
    await service.sync(db);
  });
});
