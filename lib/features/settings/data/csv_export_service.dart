import '../domain/csv_encoder.dart';
import '../domain/log_export_builder.dart';
import '../domain/log_export_item.dart';
import '../domain/log_export_repository.dart';
import 'csv_file_writer.dart';
import 'csv_sharer.dart';

/// Outcome of one export attempt (decision D14).
sealed class CsvExportResult {
  const CsvExportResult();
}

/// The CSV was built, written and handed to the share sheet.
final class CsvExportSuccess extends CsvExportResult {
  /// Creates a success carrying the number of exported session rows.
  const CsvExportSuccess(this.rowCount);

  /// Number of completed sessions written (header excluded).
  final int rowCount;

  @override
  bool operator ==(Object other) =>
      other is CsvExportSuccess && other.rowCount == rowCount;

  @override
  int get hashCode => Object.hash(CsvExportSuccess, rowCount);

  @override
  String toString() => 'CsvExportSuccess($rowCount)';
}

/// There was no completed session, so nothing was written or shared.
final class CsvExportNothingToExport extends CsvExportResult {
  /// Creates the empty result.
  const CsvExportNothingToExport();

  @override
  bool operator ==(Object other) => other is CsvExportNothingToExport;

  @override
  int get hashCode => Object.hash(CsvExportNothingToExport, null);

  @override
  String toString() => 'CsvExportNothingToExport()';
}

/// Reading, writing or sharing failed; the UI shows one generic message.
final class CsvExportFailure extends CsvExportResult {
  /// Creates the failure result.
  const CsvExportFailure();

  @override
  bool operator ==(Object other) => other is CsvExportFailure;

  @override
  int get hashCode => Object.hash(CsvExportFailure, null);

  @override
  String toString() => 'CsvExportFailure()';
}

/// One-shot CSV export trigger, faked by presentation tests.
abstract interface class CsvExporter {
  /// Exports all completed sessions; never throws.
  Future<CsvExportResult> export();
}

/// Orchestrates read -> build -> write -> share (ticket T-35).
///
/// All platform seams are injected: [LogExportRepository], [CsvFileWriter],
/// [CsvSharer], the [toLocal] wall-clock conversion and the [clock]. The
/// service never throws; every error becomes [CsvExportFailure].
final class CsvExportService implements CsvExporter {
  /// Creates the service.
  CsvExportService({
    required this._repository,
    required this._fileWriter,
    required this._sharer,
    required this._toLocal,
    required this._clock,
  });

  final LogExportRepository _repository;
  final CsvFileWriter _fileWriter;
  final CsvSharer _sharer;
  final DateTime Function(int) _toLocal;
  final int Function() _clock;

  @override
  Future<CsvExportResult> export() async {
    try {
      final List<LogExportItem> items = await _repository.loadAllCompleted();
      final List<LogExportItem> completed =
          LogExportBuilder.exportableItems(items);
      if (completed.isEmpty) return const CsvExportNothingToExport();

      final int nowMs = _clock();
      final String csv = LogExportBuilder.build(
        completed,
        toLocal: _toLocal,
        nowMs: nowMs,
      );
      final String fileName = exportFileName(_toLocal(nowMs));
      final String path = await _fileWriter.write(
        fileName,
        CsvEncoder.toExcelBytes(csv),
      );
      await _sharer.shareFile(path);
      return CsvExportSuccess(completed.length);
    } catch (_) {
      return const CsvExportFailure();
    }
  }

  /// `studymates_export_yyyyMMdd_HHmmss.csv` in local wall time (D11).
  ///
  /// Reuses [LogExportBuilder.formatLocalIso] so the filename and the
  /// `started_at`/`ended_at` columns share one zero-padded, locale-free
  /// formatter.
  static String exportFileName(DateTime local) {
    final String stamp = LogExportBuilder.formatLocalIso(local)
        .replaceAll('-', '')
        .replaceAll(':', '')
        .replaceAll('T', '_');
    return '$csvExportFilePrefix$stamp.csv';
  }
}
