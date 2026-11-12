/// Central registry of all route paths in the app.
abstract final class AppRoutes {
  static const String today = '/today';
  static const String log = '/log';
  static const String stats = '/stats';
  static const String onboarding = '/onboarding';
  static const String focus = '/focus';
  static const String setEndTime = '/end-time';
  static const String library = '/library';
  static const String projectDetail = '/library/project';
  static const String subjectDetail = '/library/project/project/subject';
  static const String sessionDetail = '/session';
  static const String sessionNew = '/session/new';
  static const String settings = '/settings';
  static const String dayDetail = '/day';

  static String sessionDetailPath(String id) => '/session/$id';
  static String dayDetailPath(String date) => '/day/$date';
  static String setEndTimePath(String id) => '/end-time/$id';
  static String projectDetailPath(String id) => '/library/project/$id';
  static String subjectDetailPath(String pid, String sid) =>
      '/library/project/$pid/subject/$sid';
}

abstract final class AppNavLabels {
  static const String today = 'Today';
  static const String log = 'Log';
  static const String stats = 'Stats';
  static const String settings = 'Settings';
}

const String kPlaceholderId = 'placeholder';
