import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:studymates/core/db/app_database.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/time/clock.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../data/csv_export_service.dart';
import '../data/csv_file_writer.dart';
import '../data/csv_sharer.dart';
import '../data/drift_log_export_repository.dart';
import '../domain/log_export_repository.dart';

/// Reads completed sessions from the app database.
final Provider<LogExportRepository> logExportRepositoryProvider =
    Provider<LogExportRepository>((Ref ref) {
      return DriftLogExportRepository(ref.watch(appDatabaseProvider));
    });

/// Writes the temporary CSV file (real temp directory).
final Provider<CsvFileWriter> csvFileWriterProvider = Provider<CsvFileWriter>(
  (Ref ref) => TempDirCsvFileWriter(),
);

/// Opens the Android share sheet.
final Provider<CsvSharer> csvSharerProvider = Provider<CsvSharer>(
  (Ref ref) => const SharePlusCsvSharer(),
);

/// The export orchestrator used by [CsvExportController].
///
/// Override in tests with a fake [CsvExporter] so `path_provider` and
/// `share_plus` are never touched.
final Provider<CsvExporter> csvExportServiceProvider = Provider<CsvExporter>(
  (Ref ref) {
    final ZoneRules zone = ref.watch(zoneRulesProvider);
    final Clock clock = ref.watch(clockProvider);
    return CsvExportService(
      repository: ref.watch(logExportRepositoryProvider),
      fileWriter: ref.watch(csvFileWriterProvider),
      sharer: ref.watch(csvSharerProvider),
      toLocal: zone.toWallClock,
      clock: clock,
    );
  },
);
