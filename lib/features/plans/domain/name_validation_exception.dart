import 'package:studymates/features/timer/domain/validation_error.dart';

/// Thrown by [NameValidator] when a name fails format validation.
class NameValidationException implements Exception {
  const NameValidationException(this.code, this.message);

  /// Creates an exception for E_NAME_EMPTY with its fixed message.
  factory NameValidationException.eNameEmpty() => const NameValidationException(
    ValidationCode.eNameEmpty,
    'Enter a name of 1 to 40 characters.',
  );

  final ValidationCode code;
  final String message;

  @override
  bool operator ==(Object other) =>
      other is NameValidationException &&
      code == other.code &&
      message == other.message;

  @override
  int get hashCode => Object.hash(code, message);

  @override
  String toString() => 'NameValidationException(${code.code}): $message';
}
