import 'package:studymates/features/plans/domain/name_validation_exception.dart';

/// Validates plan and subject names (functional spec §15).
///
/// Performs format-only validation; uniqueness (E_NAME_TAKEN) is checked
/// by repositories, not here.
final class NameValidator {
  NameValidator._();

  /// Normalises a raw name: trims whitespace and validates format.
  ///
  /// Throws [NameValidationException] with [NameValidationException.eNameEmpty]
  /// if the result is empty or longer than 40 Unicode code points.
  ///
  /// Case is preserved; inner spaces are preserved; length is counted in
  /// Unicode code points (`runes.length`), not UTF-16 code units.
  static String normalize(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.runes.length > 40) {
      throw NameValidationException.eNameEmpty();
    }
    return trimmed;
  }
}
