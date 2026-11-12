/// Maps plan/subject domain errors to the user-facing strings of spec §15.
///
/// This is the single place that turns a [RepositoryException] or
/// [NameValidationException] into the copy shown in the Add/Edit sheet.
/// Unknown errors fall back to a generic message and are logged instead of
/// being swallowed silently.
library;

import 'package:flutter/foundation.dart';
import 'package:studymates/features/plans/domain/name_validation_exception.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

/// Returns the user-facing message for [error].
///
/// The three codes that the sheet can show are mapped to their exact §15
/// copy. Anything else returns the generic message and is logged with
/// [debugPrint] so a new failure does not surface as a blank string.
String planErrorMessage(Object error) {
  final code = switch (error) {
    RepositoryException e => e.code,
    NameValidationException e => e.code,
    _ => null,
  };

  return switch (code) {
    ValidationCode.eNameEmpty => 'Enter a name of 1 to 40 characters.',
    ValidationCode.eNameTaken => 'This name already exists.',
    ValidationCode.eHasSessions => 'This has study logs. Archive it instead.',
    _ => _unknown(error),
  };
}

String _unknown(Object error) {
  debugPrint('planErrorMessage: unknown error: $error');
  return 'Something went wrong. Please try again.';
}
