import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/csv_export_service.dart';
import 'csv_export_providers.dart';

/// State of the Settings CSV export row (decision D14).
///
/// [resultToken] increases on every completed attempt, so `ref.listen` reacts
/// even when two consecutive exports produce equal results. [result] is kept
/// while a new export runs; the token is what marks a result as new.
final class CsvExportState {
  /// Creates a state.
  const CsvExportState({
    required this.isExporting,
    required this.result,
    required this.resultToken,
  });

  /// No export has run yet.
  const CsvExportState.idle()
    : isExporting = false,
      result = null,
      resultToken = 0;

  /// True while one export is in flight; the row is disabled meanwhile.
  final bool isExporting;

  /// The latest outcome, or null before the first attempt.
  final CsvExportResult? result;

  /// Monotonic counter, bumped once per completed attempt.
  final int resultToken;

  /// Whether an export is currently running.
  bool get isBusy => isExporting;

  /// Copy with the given fields replaced.
  CsvExportState copyWith({
    bool? isExporting,
    CsvExportResult? result,
    int? resultToken,
  }) {
    return CsvExportState(
      isExporting: isExporting ?? this.isExporting,
      result: result ?? this.result,
      resultToken: resultToken ?? this.resultToken,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CsvExportState &&
      other.isExporting == isExporting &&
      other.result == result &&
      other.resultToken == resultToken;

  @override
  int get hashCode => Object.hash(isExporting, result, resultToken);

  @override
  String toString() =>
      'CsvExportState(exporting: $isExporting, result: $result, '
      'token: $resultToken)';
}

/// Owns the single CSV export attempt.
///
/// [export] ignores calls while one is running, so a double tap cannot write
/// or share twice. All failures from the injected [CsvExporter] become
/// [CsvExportFailure]; the service already returns it for its own errors, and
/// the catch here covers a throwing override.
final class CsvExportController extends Notifier<CsvExportState> {
  @override
  CsvExportState build() => const CsvExportState.idle();

  /// Runs one export, unless one is already running.
  Future<void> export() async {
    if (state.isExporting) return;

    state = state.copyWith(isExporting: true);
    CsvExportResult result;
    try {
      result = await ref.read(csvExportServiceProvider).export();
    } catch (_) {
      result = const CsvExportFailure();
    }

    state = CsvExportState(
      isExporting: false,
      result: result,
      resultToken: state.resultToken + 1,
    );
  }
}

/// The Settings CSV export state.
final NotifierProvider<CsvExportController, CsvExportState>
csvExportControllerProvider =
    NotifierProvider<CsvExportController, CsvExportState>(
      CsvExportController.new,
    );
