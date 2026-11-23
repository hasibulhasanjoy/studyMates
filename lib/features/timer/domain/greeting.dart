library;

/// Returns a time-of-day greeting using the local wall-clock hour (decision D1).
///
/// - 05:00-11:59: 'Good morning'
/// - 12:00-16:59: 'Good afternoon'
/// - 17:00-04:59: 'Good evening'
String greetingFor(DateTime local) {
  final hour = local.hour;
  if (hour >= 5 && hour <= 11) return 'Good morning';
  if (hour >= 12 && hour <= 16) return 'Good afternoon';
  return 'Good evening';
}
