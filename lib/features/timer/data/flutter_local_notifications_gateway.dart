/// Real [NotificationGateway] backed by `flutter_local_notifications`.
///
/// Together with the T-18 background entry point, this is the only code allowed
/// to import `flutter_local_notifications`; `device_info_plus` is imported only
/// here. All decision logic lives in the domain layer; this file is a thin
/// adapter plus the pure plan-to-platform details mapping.

library;

import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show
        AndroidFlutterLocalNotificationsPlugin,
        AndroidInitializationSettings,
        AndroidNotificationAction,
        AndroidNotificationCategory,
        AndroidNotificationChannel,
        AndroidNotificationDetails,
        DidReceiveBackgroundNotificationResponseCallback,
        Importance,
        InitializationSettings,
        NotificationAppLaunchDetails,
        NotificationDetails,
        NotificationResponse,
        Priority,
        FlutterLocalNotificationsPlugin;

import 'package:device_info_plus/device_info_plus.dart'
    show AndroidDeviceInfo, DeviceInfoPlugin;

import 'package:studymates/features/timer/domain/notification_constants.dart';
import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/domain/timer_notification_plan.dart';

/// The small icon used by every timer notification.
const String kTimerNotificationIcon = 'ic_stat_timer';

/// Builds [AndroidNotificationDetails] from a [TimerNotificationPlan].
///
/// - channel `study_timer`, low importance, no sound, no vibration
/// - `ongoing: true`, `autoCancel: false`, `onlyAlertOnce: true`
/// - running: `usesChronometer: true`, `showWhen: true`, `when: plan.whenMs`
/// - paused: `usesChronometer: false`, `showWhen: false`
/// - actions: `showsUserInterface: false`, `cancelNotification: false`
AndroidNotificationDetails buildAndroidDetails(TimerNotificationPlan plan) {
  final bool isRunning = plan is ShowRunning;

  final List<AndroidNotificationAction> actions = switch (plan) {
    CancelNotification() => const <AndroidNotificationAction>[],
    ShowRunning(:final actions) =>
      actions.map(_toAction).toList(growable: false),
    ShowPaused(:final actions) =>
      actions.map(_toAction).toList(growable: false),
  };

  return AndroidNotificationDetails(
    NotificationConstants.channelId,
    NotificationConstants.channelName,
    channelDescription: null,
    icon: kTimerNotificationIcon,
    importance: Importance.low,
    priority: Priority.low,
    playSound: false,
    enableVibration: false,
    ongoing: true,
    autoCancel: false,
    onlyAlertOnce: true,
    showWhen: isRunning,
    when: switch (plan) {
      ShowRunning(:final whenMs) => whenMs,
      _ => null,
    },
    usesChronometer: isRunning,
    actions: actions,
    category: AndroidNotificationCategory.stopwatch,
  );
}

AndroidNotificationAction _toAction(NotificationAction action) {
  return AndroidNotificationAction(
    action.id,
    action.label,
    showsUserInterface: false,
    cancelNotification: false,
  );
}

/// The real adapter. Tests use [FakeNotificationGateway] instead.
class FlutterLocalNotificationsGateway implements NotificationGateway {
  FlutterLocalNotificationsGateway({
    this.onDidReceiveBackgroundNotificationResponse,
  }) : _plugin = FlutterLocalNotificationsPlugin();

  /// Top-level handler that runs in the background isolate for action taps.
  ///
  /// Registered by [initialize]; null in the background isolate itself and in
  /// tests that do not exercise action callbacks.
  final DidReceiveBackgroundNotificationResponseCallback?
  onDidReceiveBackgroundNotificationResponse;

  final FlutterLocalNotificationsPlugin _plugin;
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();
  bool _initialized = false;

  @override
  Future<void> initialize({
    required void Function(NotificationEvent) onEvent,
  }) async {
    if (_initialized) return;
    const android = AndroidInitializationSettings(kTimerNotificationIcon);
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        onEvent(_toEvent(response));
      },
      onDidReceiveBackgroundNotificationResponse:
          onDidReceiveBackgroundNotificationResponse,
    );
    final channel = AndroidNotificationChannel(
      NotificationConstants.channelId,
      NotificationConstants.channelName,
      description: null,
      importance: Importance.low,
      playSound: false,
      enableVibration: false,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);
    _initialized = true;
  }

  @override
  Future<void> show(TimerNotificationPlan plan) async {
    final details = buildAndroidDetails(plan);
    final notification = NotificationDetails(android: details);
    final body = plan is ShowRunning
        ? plan.body
        : plan is ShowPaused
        ? plan.body
        : '';
    final title = plan is ShowRunning
        ? plan.title
        : plan is ShowPaused
        ? plan.title
        : '';
    await _plugin.show(
      id: NotificationConstants.notificationId,
      title: title,
      body: body,
      notificationDetails: notification,
      payload: NotificationConstants.payloadOpenTimer,
    );
  }

  @override
  Future<void> cancel() async {
    await _plugin.cancel(id: NotificationConstants.notificationId);
  }

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async {
    final bool runtimeApplies = await _runtimePermissionApplies();
    final bool granted = await _areNotificationsEnabled();
    return NotificationPermissionStatus(
      granted: granted,
      runtimePermissionApplies: runtimeApplies,
    );
  }

  @override
  Future<bool> requestPermission() async {
    final bool runtimeApplies = await _runtimePermissionApplies();
    if (!runtimeApplies) return true;
    final plugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (plugin == null) return true;
    try {
      await plugin.requestNotificationsPermission();
    } catch (_) {
      // The user may have dismissed the dialog; treat as not granted.
    }
    return _areNotificationsEnabled();
  }

  @override
  Future<NotificationEvent?> getLaunchEvent() async {
    final NotificationAppLaunchDetails? details = await _plugin
        .getNotificationAppLaunchDetails();
    if (details == null) return null;
    final response = details.notificationResponse;
    if (response == null) return null;
    return _toEvent(response);
  }

  Future<bool> _runtimePermissionApplies() async {
    try {
      final AndroidDeviceInfo info = await _deviceInfo.androidInfo;
      return info.version.sdkInt >= 33;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _areNotificationsEnabled() async {
    final plugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (plugin == null) return true;
    try {
      final bool? enabled = await plugin.areNotificationsEnabled();
      return enabled ?? true;
    } catch (_) {
      return true;
    }
  }

  NotificationEvent _toEvent(NotificationResponse response) {
    return NotificationEvent(
      actionId: response.actionId,
      payload: response.payload,
    );
  }
}
