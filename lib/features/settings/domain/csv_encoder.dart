import 'dart:convert';

/// RFC 4180-style CSV text plus the bytes Excel expects (T-35).
///
/// Pure Dart: no Flutter, no I/O, no locale formatting. All amounts are
/// formatted elsewhere; this class only quotes fields and joins rows.
abstract final class CsvEncoder {
  /// The UTF-8 BOM Excel needs to detect UTF-8 and show Bangla text.
  static const List<int> excelBom = <int>[0xEF, 0xBB, 0xBF];

  /// RFC 4180 row terminator.
  static const String rowSeparator = '\r\n';

  /// Escapes one field (decision D8).
  ///
  /// `null` becomes an empty string. A field is wrapped in double quotes when
  /// it contains a comma, a double quote, CR or LF; embedded double quotes are
  /// doubled. Everything else is returned unchanged.
  static String escapeField(String? value) {
    final String text = value ?? '';
    final bool needsQuoting =
        text.contains(',') ||
        text.contains('"') ||
        text.contains('\r') ||
        text.contains('\n');
    if (!needsQuoting) return text;
    return '"${text.replaceAll('"', '""')}"';
  }

  /// Joins [fields] as one escaped row without a terminator.
  static String encodeRow(List<String?> fields) {
    return fields.map(escapeField).join(',');
  }

  /// Encodes [header] plus [rows]; every row, including the last, ends with
  /// [rowSeparator] (decision D8).
  static String encodeDocument(
    List<String> header,
    List<List<String?>> rows,
  ) {
    final StringBuffer buffer = StringBuffer();
    buffer.write(encodeRow(header));
    buffer.write(rowSeparator);
    for (final List<String?> row in rows) {
      buffer.write(encodeRow(row));
      buffer.write(rowSeparator);
    }
    return buffer.toString();
  }

  /// Returns the UTF-8 BOM followed by the UTF-8 bytes of [csvText]
  /// (decision D10).
  static List<int> toExcelBytes(String csvText) {
    return <int>[...excelBom, ...utf8.encode(csvText)];
  }
}
