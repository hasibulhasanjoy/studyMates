/// The single source of every empty, error and loading message in the app.
///
/// Keeping the copy here makes tone auditable in one place: supportive,
/// calm and warm, with no ranking, streak or "behind" language. Widgets must
/// never hard-code an empty-state line.
///
/// This file deliberately has no Flutter imports.
abstract final class EmptyStateCopy {
  // --- Empty states -------------------------------------------------------

  /// Today, no completed session and no active timer.
  static const String todayIdle = 'No sessions yet today. Ready when you are.';

  /// Today, a session is running or paused but nothing has been completed.
  static const String todayRunning =
      'Your running session will appear here once you stop it.';

  /// Log with no session in the database and no filter.
  static const String logEmpty =
      'Your study log is empty. Every session you track will show up here.';

  /// Log with active filters that match nothing.
  static const String logFiltered = 'No sessions match these filters.';

  /// Stats > Day for the current study day.
  static const String statsDayToday =
      'No study time yet today. Ready when you are.';

  /// Stats > Day for another day.
  static const String statsDayOther = 'Nothing logged on this day.';

  /// Stats > Week with no completed session in the seven days.
  static const String statsWeek = 'No study time logged in this week.';

  /// Stats > Month with no completed session in the month.
  static const String statsMonth = 'No study time logged in this month.';

  /// Stats with an active plan/subject filter that matches nothing.
  static const String statsFiltered = 'Nothing matches this filter.';

  /// Day Detail for a study day with no completed session.
  static const String dayDetailEmpty = 'No sessions on this day.';

  /// Plan Detail with no non-archived subject.
  static const String planNoSubjects =
      'No subjects in this plan yet. Add one to see what you study.';

  /// Subject Detail with no completed session.
  static const String subjectNoSessions = 'No sessions for this subject yet.';

  /// Subject Picker when no non-archived subject exists at all.
  static const String pickerNoSubjects =
      'No subjects yet. You can study without one, or add your first.';

  /// Subject Picker when the search text matches nothing.
  static String pickerNoMatch(String query) => 'No subjects match "$query".';

  /// Inline hint under a plan header that has no subjects.
  static const String pickerPlanNoSubjects = 'No subjects yet';

  /// Library with "show archived" on and nothing archived.
  static const String libraryNoArchived =
      'Nothing archived. Archived items stay out of your pickers but keep '
      'their history.';

  /// Library fallback when the plans stream yields no plan at all.
  static const String libraryNoPlans = 'No plans yet. Add your first one.';

  /// Settings CSV export with zero sessions.
  static const String exportNoLogs = 'No sessions to export yet.';

  // --- Errors -------------------------------------------------------------

  /// The only line shown when an async read fails; the raw error is logged.
  static const String errorGeneric = 'Something went wrong. Please try again.';

  /// Startup headline when the local database cannot be opened.
  static const String startupFailureTitle =
      'StudyMate could not open your data';

  /// Startup explanation: calm, generic and free of any technical detail.
  static const String startupFailure =
      'Something went wrong while preparing your study data on this device. '
      'Close the app and open it again.';

  // --- Action labels ------------------------------------------------------

  /// Opens the manual add screen from a screen that already tracks sessions.
  static const String addSession = 'Add a session';

  /// Opens the manual add screen for a past session.
  static const String addPastSession = 'Add a past session';

  /// Resets every filter on the Log screen.
  static const String clearFilters = 'Clear filters';

  /// Resets the plan/subject filter on Stats.
  static const String clearFilter = 'Clear filter';

  /// Switches to the Today tab so the user can start a session.
  static const String startStudying = 'Start studying';

  /// Moves the Stats selection back to today.
  static const String goToToday = 'Go to today';

  /// Adds a subject to the current plan.
  static const String addSubject = 'Add subject';

  /// Opens the Add subject sheet from the picker.
  static const String newSubject = 'New subject';

  /// Adds a plan from the Library.
  static const String addPlan = 'Add plan';

  /// Retries a failed async read.
  static const String tryAgain = 'Try again';

  /// Closes the app after a startup failure so the user can reopen it.
  static const String closeApp = 'Close app';

  /// Every fixed string, for tone and spelling tests.
  static const List<String> all = <String>[
    todayIdle,
    todayRunning,
    logEmpty,
    logFiltered,
    statsDayToday,
    statsDayOther,
    statsWeek,
    statsMonth,
    statsFiltered,
    dayDetailEmpty,
    planNoSubjects,
    subjectNoSessions,
    pickerNoSubjects,
    pickerPlanNoSubjects,
    libraryNoArchived,
    libraryNoPlans,
    exportNoLogs,
    errorGeneric,
    startupFailureTitle,
    startupFailure,
    addSession,
    addPastSession,
    clearFilters,
    clearFilter,
    startStudying,
    goToToday,
    addSubject,
    newSubject,
    addPlan,
    tryAgain,
    closeApp,
  ];
}
