import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/onboarding/domain/onboarding_draft.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

void main() {
  group('OnboardingDraft names', () {
    test('empty and whitespace-only plan names are not hasPlan', () {
      expect(const OnboardingDraft().hasPlan, isFalse);
      expect(const OnboardingDraft(planName: '   ').hasPlan, isFalse);
      expect(const OnboardingDraft(planName: '\t\n').hasPlan, isFalse);
    });

    test('a non-empty plan name is hasPlan and normalized trims it', () {
      const draft = OnboardingDraft(
        planName: '  BCS  ',
        subjectName: '  English  ',
      );

      expect(draft.hasPlan, isTrue);
      expect(draft.hasSubject, isTrue);
      expect(draft.normalized().planName, 'BCS');
      expect(draft.normalized().subjectName, 'English');
    });

    test('40 characters is a valid plan name', () {
      final name = 'a' * 40;
      expect(OnboardingDraft.planNameErrorCode(name), isNull);
      expect(OnboardingDraft(planName: 'a' * 40).hasPlan, isTrue);
    });

    test('41 characters is E_NAME_EMPTY', () {
      expect(
        OnboardingDraft.planNameErrorCode('a' * 41),
        ValidationCode.eNameEmpty,
      );
    });

    test('a Bangla plan name is valid', () {
      expect(OnboardingDraft.planNameErrorCode('ইংরেজি'), isNull);
      expect(const OnboardingDraft(planName: 'ইংরেজি').hasPlan, isTrue);
    });

    test('a subject without a plan is ignored', () {
      const draft = OnboardingDraft(subjectName: 'English');
      expect(draft.hasSubject, isFalse);
      expect(draft.normalized().subjectName, '');
      expect(draft.normalized().hasSubject, isFalse);
    });

    test('an empty subject is valid', () {
      expect(OnboardingDraft.subjectNameErrorCode(''), isNull);
      expect(OnboardingDraft.subjectNameErrorCode('   '), isNull);
    });

    test('a 41-character subject is E_NAME_EMPTY', () {
      expect(
        OnboardingDraft.subjectNameErrorCode('a' * 41),
        ValidationCode.eNameEmpty,
      );
    });

    test('normalized drops the subject when the plan is blank', () {
      const draft = OnboardingDraft(planName: '   ', subjectName: 'English');
      expect(draft.normalized().planName, '');
      expect(draft.normalized().subjectName, '');
    });
  });

  group('OnboardingDraft day start', () {
    test('defaults to 0', () {
      expect(const OnboardingDraft().dayStartMinutes, 0);
      expect(const OnboardingDraft().hasValidDayStart, isTrue);
    });

    test('-1 and 1440 are invalid', () {
      expect(isValidDayStartMinutes(-1), isFalse);
      expect(isValidDayStartMinutes(1440), isFalse);
      expect(
        const OnboardingDraft(dayStartMinutes: -1).hasValidDayStart,
        isFalse,
      );
      expect(
        const OnboardingDraft(dayStartMinutes: 1440).hasValidDayStart,
        isFalse,
      );
    });

    test('0 and 1439 are valid', () {
      expect(isValidDayStartMinutes(0), isTrue);
      expect(isValidDayStartMinutes(1439), isTrue);
    });
  });

  group('OnboardingDraft copyWith', () {
    test('keeps the fields it is not given', () {
      const draft = OnboardingDraft(
        planName: 'BCS',
        planColorArgb: 0xFF2BB5A0,
        subjectName: 'English',
        dayStartMinutes: 240,
      );

      final changed = draft.copyWith(planName: 'GK');

      expect(changed.planName, 'GK');
      expect(changed.planColorArgb, 0xFF2BB5A0);
      expect(changed.subjectName, 'English');
      expect(changed.dayStartMinutes, 240);
    });
  });
}
