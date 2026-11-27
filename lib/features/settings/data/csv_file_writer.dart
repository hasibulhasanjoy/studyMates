import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Prefix shared by every CSV export temp file (decision D11).
const String csvExportFilePrefix = 'studymates_export_';

/// Writes export bytes to a file and returns its absolute path.
///
/// Abstracted so the export service and its tests never touch
/// `path_provider` (a platform channel).
abstract interface class CsvFileWriter {
  /// Writes [bytes] as [fileName] and returns the absolute path.
  Future<String> write(String fileName, List<int> bytes);
}

/// [CsvFileWriter] backed by `path_provider`'s temporary directory.
///
/// Old `studymates_export_*.csv` files are removed first, ignoring errors, so
/// repeated exports do not pile up in the cache directory. [directoryProvider]
/// is injectable so a test can pass a real temporary directory without the
/// platform channel.
final class TempDirCsvFileWriter implements CsvFileWriter {
  /// Creates a writer; [directoryProvider] defaults to
  /// `getTemporaryDirectory`.
  TempDirCsvFileWriter({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getTemporaryDirectory;

  final Future<Directory> Function() _directoryProvider;

  @override
  Future<String> write(String fileName, List<int> bytes) async {
    final Directory directory = await _directoryProvider();
    await directory.create(recursive: true);
    await _deleteOldExports(directory, keep: fileName);
    final File file = File(_join(directory.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file.absolute.path;
  }

  Future<void> _deleteOldExports(
    Directory directory, {
    required String keep,
  }) async {
    try {
      await for (final FileSystemEntity entity in directory.list()) {
        if (entity is! File) continue;
        final String name = entity.uri.pathSegments.last;
        if (name == keep) continue;
        if (!name.startsWith(csvExportFilePrefix) ||
            !name.endsWith('.csv')) {
          continue;
        }
        try {
          await entity.delete();
        } catch (_) {
          // Best effort only; an undeletable old export must not fail the
          // new one.
        }
      }
    } catch (_) {
      // A listing failure is equally harmless: the new file still gets
      // written.
    }
  }

  String _join(String directory, String fileName) {
    final String separator = Platform.pathSeparator;
    return directory.endsWith(separator)
        ? '$directory$fileName'
        : '$directory$separator$fileName';
  }
}
