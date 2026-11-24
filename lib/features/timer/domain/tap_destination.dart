/// The decision a notification tap should take.
///
/// Pure, no I/O, so it can be unit-tested directly.
final class TapDestination {
  const TapDestination._(this.route);

  /// Open the Focus Screen (a session is active).
  static const TapDestination focus = TapDestination._('focus');

  /// Open the Today tab (no active session).
  static const TapDestination today = TapDestination._('today');

  final String route;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is TapDestination && other.route == route);

  @override
  int get hashCode => route.hashCode;

  @override
  String toString() => 'TapDestination($route)';
}

/// Decides where a notification content tap should land.
///
/// Tapping the notification opens the Focus Screen when a session is active,
/// otherwise Today (functional spec §14, UI spec §7).
TapDestination decideTapDestination({required bool hasActiveSession}) =>
    hasActiveSession ? TapDestination.focus : TapDestination.today;