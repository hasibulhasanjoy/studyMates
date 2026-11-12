import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/plans/domain/repository_exception.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

void main() {
  group('RepositoryException', () {
    test('E_NAME_EMPTY has correct code and message', () {
      const e = RepositoryException(
        ValidationCode.eNameEmpty,
        'Enter a name of 1 to 40 characters.',
      );
      expect(e.code, ValidationCode.eNameEmpty);
      expect(e.code.code, 'E_NAME_EMPTY');
      expect(e.message, 'Enter a name of 1 to 40 characters.');
    });

    test('E_NAME_TAKEN has correct code and message', () {
      const e = RepositoryException(
        ValidationCode.eNameTaken,
        'This name already exists.',
      );
      expect(e.code, ValidationCode.eNameTaken);
      expect(e.code.code, 'E_NAME_TAKEN');
      expect(e.message, 'This name already exists.');
    });

    test('E_HAS_SESSIONS has correct code and message', () {
      const e = RepositoryException(
        ValidationCode.eHasSessions,
        'This has study logs. Archive it instead.',
      );
      expect(e.code, ValidationCode.eHasSessions);
      expect(e.code.code, 'E_HAS_SESSIONS');
      expect(e.message, 'This has study logs. Archive it instead.');
    });

    test('E_DEFAULT_PLAN has correct code and message', () {
      const e = RepositoryException(
        ValidationCode.eDefaultPlan,
        'The default plan cannot be deleted or archived.',
      );
      expect(e.code, ValidationCode.eDefaultPlan);
      expect(e.code.code, 'E_DEFAULT_PLAN');
      expect(e.message, 'The default plan cannot be deleted or archived.');
    });

    test('E_PLAN_ARCHIVED has correct code and message', () {
      const e = RepositoryException(
        ValidationCode.ePlanArchived,
        'This plan is archived. Unarchive it first.',
      );
      expect(e.code, ValidationCode.ePlanArchived);
      expect(e.code.code, 'E_PLAN_ARCHIVED');
      expect(e.message, 'This plan is archived. Unarchive it first.');
    });

    test('E_NOT_FOUND has correct code and message', () {
      const e = RepositoryException(
        ValidationCode.eNotFound,
        'This item no longer exists.',
      );
      expect(e.code, ValidationCode.eNotFound);
      expect(e.code.code, 'E_NOT_FOUND');
      expect(e.message, 'This item no longer exists.');
    });

    test('equality: same code and message are equal', () {
      const a = RepositoryException(ValidationCode.eNameEmpty, 'msg');
      const b = RepositoryException(ValidationCode.eNameEmpty, 'msg');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('equality: different code makes unequal', () {
      const a = RepositoryException(ValidationCode.eNameEmpty, 'msg');
      const b = RepositoryException(ValidationCode.eNameTaken, 'msg');
      expect(a == b, isFalse);
    });

    test('equality: different message makes unequal', () {
      const a = RepositoryException(ValidationCode.eNameEmpty, 'msg1');
      const b = RepositoryException(ValidationCode.eNameEmpty, 'msg2');
      expect(a == b, isFalse);
    });

    test('toString includes code identifier and message', () {
      const e = RepositoryException(ValidationCode.eNameEmpty, 'Enter a name');
      expect(e.toString(), 'RepositoryException(E_NAME_EMPTY): Enter a name');
    });
  });
}
