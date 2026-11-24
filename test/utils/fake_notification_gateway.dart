/// Fake [NotificationGateway] for tests.
///
/// Records every `show`/`cancel`, lets tests set the permission status, throw
/// on demand, and emit [NotificationEvent]s to simulate taps and actions.

library;

import 'dart:async';

import 'package:studymates/features/timer/domain/notification_gateway.dart';
import 'package:studymates/features/timer/domain/timer_notification_plan.dart';

/// A test double for [NotificationGateway].
class FakeNotificationGateway implements NotificationGateway {
  FakeNotificationGateway({
    NotificationPermissionStatus? permission,
    this.throwOnShow,
    this.throwOnCancel,
    this.throwOnInitialize,
    this.throwOnRequestPermission,
    this.throwOnGetLaunchEvent,
    this.throwOnGetPermissionStatus,
  }) : _permission =
           permission ??
           const NotificationPermissionStatus(
             granted: true,
             runtimePermissionApplies: false,
           );

  NotificationPermissionStatus _permission;

  final bool? throwOnShow;
  final bool? throwOnCancel;
  final bool? throwOnInitialize;
  final bool? throwOnRequestPermission;
  final bool? throwOnGetLaunchEvent;
  final bool? throwOnGetPermissionStatus;

  final List<TimerNotificationPlan> shown = [];
  int cancelCount = 0;
  int showCount = 0;
  int initializeCount = 0;
  int getLaunchEventCount = 0;
  int getPermissionStatusCount = 0;
  int requestPermissionCount = 0;
  bool initialized = false;
  bool permissionRequested = false;
  NotificationEvent? launchEvent;
  final StreamController<NotificationEvent> _eventController =
      StreamController<NotificationEvent>.broadcast();

  /// Emit a notification event to listeners (tap or action press).
  void emitEvent(NotificationEvent event) {
    if (!_eventController.isClosed) {
      _eventController.add(event);
    }
  }

  /// Simulate the app being cold-started by a notification tap.
  void setLaunchEvent(NotificationEvent? event) {
    launchEvent = event;
  }

  void setPermission(NotificationPermissionStatus status) {
    _permission = status;
  }

  @override
  Future<void> initialize({
    required void Function(NotificationEvent) onEvent,
  }) async {
    initializeCount++;
    initialized = true;
    if (throwOnInitialize == true) {
      throw Exception('initialize failed (fake)');
    }
    _eventController.stream.listen(onEvent);
  }

  @override
  Future<void> show(TimerNotificationPlan plan) async {
    showCount++;
    if (throwOnShow == true) {
      throw Exception('show failed (fake)');
    }
    shown.add(plan);
  }

  @override
  Future<void> cancel() async {
    cancelCount++;
    if (throwOnCancel == true) {
      throw Exception('cancel failed (fake)');
    }
  }

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async {
    getPermissionStatusCount++;
    if (throwOnGetPermissionStatus == true) {
      throw Exception('getPermissionStatus failed (fake)');
    }
    return _permission;
  }

  @override
  Future<bool> requestPermission() async {
    requestPermissionCount++;
    permissionRequested = true;
    if (throwOnRequestPermission == true) {
      throw Exception('requestPermission failed (fake)');
    }
    return _permission.granted;
  }

  @override
  Future<NotificationEvent?> getLaunchEvent() async {
    getLaunchEventCount++;
    if (throwOnGetLaunchEvent == true) {
      throw Exception('getLaunchEvent failed (fake)');
    }
    return launchEvent;
  }
}
