import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/plans/domain/subject.dart';

void main() {
  group('Subject', () {
    test('creates with all fields', () {
      const subject = Subject(
        id: 's1',
        planId: 'p1',
        name: 'English',
        color: 0xFF4285F4,
        isArchived: false,
        createdAt: 1000,
        updatedAt: 2000,
      );
      expect(subject.id, 's1');
      expect(subject.planId, 'p1');
      expect(subject.name, 'English');
      expect(subject.color, 0xFF4285F4);
      expect(subject.isArchived, false);
      expect(subject.createdAt, 1000);
      expect(subject.updatedAt, 2000);
    });

    test('creates with null color (inherit plan colour)', () {
      const subject = Subject(
        id: 's1',
        planId: 'p1',
        name: 'English',
        color: null,
        isArchived: false,
        createdAt: 1000,
        updatedAt: 2000,
      );
      expect(subject.color, isNull);
    });

    group('copyWith', () {
      const original = Subject(
        id: 's1',
        planId: 'p1',
        name: 'English',
        color: 0xFF4285F4,
        isArchived: false,
        createdAt: 1000,
        updatedAt: 2000,
      );

      test('no arguments returns equal copy', () {
        expect(original.copyWith(), original);
      });

      test('changes only the given field', () {
        final changed = original.copyWith(name: 'Math');
        expect(changed.name, 'Math');
        expect(changed.color, 0xFF4285F4);
        expect(changed.planId, 'p1');
        expect(changed.isArchived, false);
      });

      test('color can be set back to null', () {
        final changed = original.copyWith(color: null);
        expect(changed.color, isNull);
        expect(changed.name, 'English');
      });

      test('null color can be set to a value', () {
        const nullColorSubject = Subject(
          id: 's1',
          planId: 'p1',
          name: 'English',
          color: null,
          isArchived: false,
          createdAt: 1000,
          updatedAt: 2000,
        );
        final changed = nullColorSubject.copyWith(color: 0xFFEA4335);
        expect(changed.color, 0xFFEA4335);
      });
    });

    group('equality', () {
      test('equal subjects have same hash code', () {
        const a = Subject(
          id: 's1',
          planId: 'p1',
          name: 'English',
          color: 0xFF4285F4,
          isArchived: false,
          createdAt: 1000,
          updatedAt: 2000,
        );
        const b = Subject(
          id: 's1',
          planId: 'p1',
          name: 'English',
          color: 0xFF4285F4,
          isArchived: false,
          createdAt: 1000,
          updatedAt: 2000,
        );
        expect(a, b);
        expect(a.hashCode, b.hashCode);
      });

      test('different field makes subjects unequal', () {
        const a = Subject(
          id: 's1',
          planId: 'p1',
          name: 'English',
          color: 0xFF4285F4,
          isArchived: false,
          createdAt: 1000,
          updatedAt: 2000,
        );
        expect(a == a.copyWith(id: 's2'), isFalse);
        expect(a == a.copyWith(planId: 'p2'), isFalse);
        expect(a == a.copyWith(name: 'Math'), isFalse);
        expect(a == a.copyWith(color: 0xFFEA4335), isFalse);
        expect(a == a.copyWith(isArchived: true), isFalse);
      });

      test('different runtime type is not equal', () {
        const subject = Subject(
          id: 's1',
          planId: 'p1',
          name: 'English',
          color: 0xFF4285F4,
          isArchived: false,
          createdAt: 1000,
          updatedAt: 2000,
        );
        // ignore: unrelated_type_equality_checks
        expect(subject == Object(), isFalse);
      });
    });

    test('toString contains id and name', () {
      const subject = Subject(
        id: 's1',
        planId: 'p1',
        name: 'English',
        color: 0xFF4285F4,
        isArchived: false,
        createdAt: 1000,
        updatedAt: 2000,
      );
      expect(subject.toString(), contains('s1'));
      expect(subject.toString(), contains('English'));
    });
  });
}
