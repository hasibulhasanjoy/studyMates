import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/plans/domain/name_validation_exception.dart';
import 'package:studymates/features/plans/domain/name_validator.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

void main() {
  group('NameValidator.normalize', () {
    test('empty string throws E_NAME_EMPTY with exact message', () {
      expect(
        () => NameValidator.normalize(''),
        throwsA(
          isA<NameValidationException>().having(
            (e) => e.code,
            'code',
            ValidationCode.eNameEmpty,
          ),
        ),
      );
      try {
        NameValidator.normalize('');
      } on NameValidationException catch (e) {
        expect(e.code.code, 'E_NAME_EMPTY');
        expect(e.message, 'Enter a name of 1 to 40 characters.');
      }
    });

    test('whitespace-only throws E_NAME_EMPTY', () {
      expect(
        () => NameValidator.normalize('   \t\n  '),
        throwsA(isA<NameValidationException>()),
      );
    });

    test('a normal name is returned unchanged', () {
      expect(NameValidator.normalize('BCS'), 'BCS');
      expect(NameValidator.normalize('Interview Prep'), 'Interview Prep');
    });

    test('leading and trailing spaces are trimmed', () {
      expect(NameValidator.normalize('  BCS  '), 'BCS');
      expect(NameValidator.normalize('\tEnglish\n'), 'English');
    });

    test('exactly 40 characters (ASCII) is accepted', () {
      final name = 'a' * 40;
      expect(name.runes.length, 40);
      expect(NameValidator.normalize(name), name);
    });

    test('41 characters throws E_NAME_EMPTY', () {
      final name = 'a' * 41;
      expect(name.runes.length, 41);
      expect(
        () => NameValidator.normalize(name),
        throwsA(isA<NameValidationException>()),
      );
    });

    test('40-rune Bangla name is accepted', () {
      // 'বাংলা' is 5 runes (5 Bangla characters).
      // 8 repetitions = 40 runes total.
      final banglaName = 'বাংলা' * 8;
      expect(banglaName.runes.length, 40);
      expect(NameValidator.normalize(banglaName), banglaName);
    });

    test('40 runes with more UTF-16 units (emoji) is accepted', () {
      // Each emoji is one rune but occupies 1-4 UTF-16 code units.
      final emoji40 = '😀' * 40;
      expect(emoji40.runes.length, 40);
      // String.length is UTF-16 code units (80 for 40 emoji pairs).
      expect(emoji40.length, greaterThan(40));
      expect(NameValidator.normalize(emoji40), emoji40);
    });

    test('41 emoji throws E_NAME_EMPTY', () {
      final emoji41 = '😀' * 41;
      expect(emoji41.runes.length, 41);
      expect(
        () => NameValidator.normalize(emoji41),
        throwsA(isA<NameValidationException>()),
      );
    });

    test('inner spaces are preserved', () {
      expect(NameValidator.normalize('Interview  Prep'), 'Interview  Prep');
    });

    test('case is preserved', () {
      expect(NameValidator.normalize('BCS'), 'BCS');
      expect(NameValidator.normalize('bcs'), 'bcs');
      expect(NameValidator.normalize('Bcs'), 'Bcs');
    });

    test('trim does not remove inner spaces', () {
      // Three spaces between words.
      expect(NameValidator.normalize('English   Grammar'), 'English   Grammar');
    });
  });

  group('NameValidationException', () {
    test('E_NAME_EMPTY exception has correct code and message', () {
      try {
        NameValidator.normalize('');
      } on NameValidationException catch (e) {
        expect(e.code, ValidationCode.eNameEmpty);
        expect(e.code.code, 'E_NAME_EMPTY');
        expect(e.message, 'Enter a name of 1 to 40 characters.');
      }
    });

    test('toString includes code identifier and message', () {
      try {
        NameValidator.normalize('');
      } on NameValidationException catch (e) {
        expect(e.toString(), contains('E_NAME_EMPTY'));
        expect(e.toString(), contains('Enter a name'));
      }
    });
  });
}
