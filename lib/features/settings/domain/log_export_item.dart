import '../../timer/domain/session.dart';

/// One row the CSV export builder can write (ticket T-35).
///
/// Carries the existing session aggregate (header plus segments) together with
/// the current plan and subject names. Renaming a plan or subject therefore
/// changes the exported row, matching FR-PLN-3. Immutable and logic-free: the
/// builder owns all formatting and selection decisions.
final class LogExportItem {
  /// Creates an export row for [session] with its current names.
  const LogExportItem({
    required this.session,
    required this.planName,
    required this.subjectName,
  });

  /// The completed session, including its segments.
  final Session session;

  /// The plan's current name.
  final String planName;

  /// The subject's current name, or null when the session has none.
  final String? subjectName;
}
