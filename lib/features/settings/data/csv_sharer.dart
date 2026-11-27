import 'package:share_plus/share_plus.dart';

/// Opens the platform share sheet for a written CSV file (decision D12).
///
/// Abstracted so the export service and its tests never invoke `share_plus`,
/// which needs a platform channel.
abstract interface class CsvSharer {
  /// Shares the file at [path] as `text/csv`.
  Future<void> shareFile(String path);
}

/// [CsvSharer] backed by the `share_plus` share sheet (v13 API).
///
/// A dismissed sheet is not an error and is ignored; only a platform failure
/// throws.
final class SharePlusCsvSharer implements CsvSharer {
  /// Creates the sharer.
  const SharePlusCsvSharer();

  @override
  Future<void> shareFile(String path) async {
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(path, mimeType: 'text/csv')],
        subject: 'StudyMates export',
      ),
    );
  }
}
