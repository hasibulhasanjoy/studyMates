import 'log_export_item.dart';

/// Reads every finished session for the CSV export (ticket T-35).
///
/// One-shot read only: the export is a snapshot, not a reactive view.
abstract interface class LogExportRepository {
  /// All COMPLETED sessions, oldest first, with current plan/subject names
  /// and their segments. RUNNING/PAUSED sessions are excluded (D1).
  Future<List<LogExportItem>> loadAllCompleted();
}
