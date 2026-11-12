import 'package:studymates/features/timer/domain/validation_error.dart';

/// Thrown by a plan/subject repository when an operation fails.
///
/// Carries the [code] (from [ValidationCode]) and its [message].
class RepositoryException implements Exception {
  const RepositoryException(this.code, this.message);

  final ValidationCode code;
  final String message;

  @override
  bool operator ==(Object other) =>
      other is RepositoryException &&
      code == other.code &&
      message == other.message;

  @override
  int get hashCode => Object.hash(code, message);

  @override
  String toString() => 'RepositoryException(${code.code}): $message';
}
