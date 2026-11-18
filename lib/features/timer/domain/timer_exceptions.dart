/// Thrown when a timer action is not allowed in the current session state.
class InvalidTransitionException implements Exception {
  const InvalidTransitionException({required this.from, required this.action});

  /// State name before the action, e.g. `none`, `RUNNING`, `PAUSED`.
  final String from;

  /// Attempted action, e.g. `start`, `pause`, `resume`, `stop`, `discard`.
  final String action;

  @override
  String toString() =>
      'InvalidTransitionException(from: $from, action: $action)';
}
