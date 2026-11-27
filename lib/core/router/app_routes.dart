/// Central registry of all route paths in the app.
abstract final class AppRoutes {
  static const String today = '/today';
  static const String log = '/log';
  static const String stats = '/stats';
  static const String onboarding = '/onboarding';

  /// Neutral holding route while the first settings read is in flight.
  static const String launch = '/launch';
  static const String focus = '/focus';
  static const String setEndTime = '/end-time';
  static const String library = '/library';

  /// Relative segments for the detail routes.
  ///
  /// Both are nested under [library] so back navigation walks
  /// Library → Plan Detail → Subject Detail.
  static const String planSegment = 'plan';
  static const String subjectSegment = 'subject';
  static const String planIdParam = 'planId';
  static const String subjectIdParam = 'subjectId';

  static const String sessionDetail = '/session';
  static const String sessionNew = '/session/new';
  static const String settings = '/settings';
  static const String dayDetail = '/day';

  static String sessionDetailPath(String id) => '/session/$id';
  static String dayDetailPath(String date) => '/day/$date';
  static String setEndTimePath(String id) => '/end-time/$id';

  /// Full path of the Plan Detail screen for [planId].
  static String planDetailPath(String planId) =>
      '$library/$planSegment/$planId';

  /// Full path of the Subject Detail screen for [subjectId] inside [planId].
  static String subjectDetailPath(String planId, String subjectId) =>
      '$library/$planSegment/$planId/$subjectSegment/$subjectId';
}

abstract final class AppNavLabels {
  static const String today = 'Today';
  static const String log = 'Log';
  static const String stats = 'Stats';
  static const String settings = 'Settings';
}
