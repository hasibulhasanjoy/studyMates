import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/tokens.dart';
import '../../data/csv_export_service.dart';
import '../csv_export_controller.dart';

/// Message shown when there is no completed session to export (D14).
const String kCsvExportEmptyMessage =
    'Nothing to export yet. Finish a study session first.';

/// Message shown when reading, writing or sharing failed (D14).
const String kCsvExportFailureMessage =
    "Couldn't export your logs. Please try again.";

/// The Settings "Export all logs (CSV)" row (ticket T-35, UI spec §5.11).
///
/// While an export runs the row is disabled and shows a small progress
/// indicator, so a double tap cannot write or share twice. Success is silent;
/// an empty export and a failure each show the fixed message from D14.
class ExportCsvTile extends ConsumerWidget {
  /// Creates the row.
  const ExportCsvTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CsvExportState state = ref.watch(csvExportControllerProvider);

    ref.listen<CsvExportState>(csvExportControllerProvider, (
      CsvExportState? previous,
      CsvExportState next,
    ) {
      if (next.resultToken == 0 ||
          next.resultToken == previous?.resultToken) {
        return;
      }
      final String? message = switch (next.result) {
        CsvExportNothingToExport() => kCsvExportEmptyMessage,
        CsvExportFailure() => kCsvExportFailureMessage,
        _ => null,
      };
      if (message == null) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    });

    return ListTile(
      key: const Key('export_csv_tile'),
      minTileHeight: kMinTouchTarget,
      enabled: !state.isExporting,
      leading: const Icon(Symbols.file_download_rounded),
      title: const Text('Export all logs (CSV)'),
      subtitle: const Text('Share your study logs as a spreadsheet file.'),
      trailing: state.isExporting
          ? const SizedBox(
              width: kExportProgressSize,
              height: kExportProgressSize,
              child: CircularProgressIndicator(
                strokeWidth: kExportProgressStrokeWidth,
              ),
            )
          : null,
      onTap: state.isExporting
          ? null
          : () {
              ref.read(csvExportControllerProvider.notifier).export();
            },
    );
  }
}
