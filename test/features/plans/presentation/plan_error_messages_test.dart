import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/plans/domain/name_validation_exception.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/plans/presentation/plan_error_messages.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

void main() {
  group('planErrorMessage', () {
    test('E_NAME_EMPTY returns the exact message', () {
      expect(
        planErrorMessage(
          const RepositoryException(ValidationCode.eNameEmpty, ''),
        ),
        'Enter a name of 1 to 40 characters.',
      );
    });

    test('E_NAME_TAKEN returns the exact message', () {
      expect(
        planErrorMessage(
          const RepositoryException(ValidationCode.eNameTaken, ''),
        ),
        'This name already exists.',
      );
    });

    test('E_HAS_SESSIONS returns the exact message', () {
      expect(
        planErrorMessage(
          const RepositoryException(ValidationCode.eHasSessions, ''),
        ),
        'This has study logs. Archive it instead.',
      );
    });

    test('NameValidationException(E_NAME_EMPTY) returns the exact message', () {
      expect(
        planErrorMessage(NameValidationException.eNameEmpty()),
        'Enter a name of 1 to 40 characters.',
      );
    });

    test('an unknown error returns the generic message', () {
      expect(
        planErrorMessage(Exception('boom')),
        'Something went wrong. Please try again.',
      );
    });

    test('no returned message is empty', () {
      for (final code in ValidationCode.values) {
        final message = planErrorMessage(
          RepositoryException(code, code.template),
        );
        expect(message, isNotEmpty, reason: code.code);
      }
    });
  });
}
