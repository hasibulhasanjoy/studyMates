import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/plans/domain/plan.dart';

void main() {
  group('Plan', () {
    test('creates with all fields', () {
      const plan = Plan(
        id: 'p1',
        name: 'BCS',
        color: 0xFF4285F4,
        icon: 'book',
        isArchived: false,
        isDefault: false,
        createdAt: 1000,
        updatedAt: 2000,
      );
      expect(plan.id, 'p1');
      expect(plan.name, 'BCS');
      expect(plan.color, 0xFF4285F4);
      expect(plan.icon, 'book');
      expect(plan.isArchived, false);
      expect(plan.isDefault, false);
      expect(plan.createdAt, 1000);
      expect(plan.updatedAt, 2000);
    });

    group('copyWith', () {
      const original = Plan(
        id: 'p1',
        name: 'BCS',
        color: 0xFF4285F4,
        icon: 'book',
        isArchived: false,
        isDefault: false,
        createdAt: 1000,
        updatedAt: 2000,
      );

      test('no arguments returns equal copy', () {
        expect(original.copyWith(), original);
      });

      test('changes only the given field', () {
        final changed = original.copyWith(name: 'Interview Prep');
        expect(changed.name, 'Interview Prep');
        expect(changed.color, 0xFF4285F4);
        expect(changed.icon, 'book');
        expect(changed.isArchived, false);
        expect(changed.isDefault, false);
      });

      test('changes multiple fields at once', () {
        final changed = original.copyWith(
          color: 0xFFEA4335,
          icon: 'star',
          isArchived: true,
        );
        expect(changed.name, 'BCS');
        expect(changed.color, 0xFFEA4335);
        expect(changed.icon, 'star');
        expect(changed.isArchived, true);
      });
    });

    group('equality', () {
      test('equal plans have same hash code', () {
        const a = Plan(
          id: 'p1',
          name: 'BCS',
          color: 0xFF4285F4,
          icon: 'book',
          isArchived: false,
          isDefault: false,
          createdAt: 1000,
          updatedAt: 2000,
        );
        const b = Plan(
          id: 'p1',
          name: 'BCS',
          color: 0xFF4285F4,
          icon: 'book',
          isArchived: false,
          isDefault: false,
          createdAt: 1000,
          updatedAt: 2000,
        );
        expect(a, b);
        expect(a.hashCode, b.hashCode);
      });

      test('different field makes plans unequal', () {
        const a = Plan(
          id: 'p1',
          name: 'BCS',
          color: 0xFF4285F4,
          icon: 'book',
          isArchived: false,
          isDefault: false,
          createdAt: 1000,
          updatedAt: 2000,
        );
        final differentId = a.copyWith(id: 'p2');
        final differentName = a.copyWith(name: 'Interview');
        final differentColor = a.copyWith(color: 0xFFEA4335);
        final differentIcon = a.copyWith(icon: 'star');
        final differentArchived = a.copyWith(isArchived: true);
        final differentDefault = a.copyWith(isDefault: true);

        expect(a == differentId, isFalse);
        expect(a == differentName, isFalse);
        expect(a == differentColor, isFalse);
        expect(a == differentIcon, isFalse);
        expect(a == differentArchived, isFalse);
        expect(a == differentDefault, isFalse);
      });

      test('different runtime type is not equal', () {
        const plan = Plan(
          id: 'p1',
          name: 'BCS',
          color: 0xFF4285F4,
          icon: 'book',
          isArchived: false,
          isDefault: false,
          createdAt: 1000,
          updatedAt: 2000,
        );
        // ignore: unrelated_type_equality_checks
        expect(plan == Object(), isFalse);
      });
    });

    test('toString contains id and name', () {
      const plan = Plan(
        id: 'p1',
        name: 'BCS',
        color: 0xFF4285F4,
        icon: 'book',
        isArchived: false,
        isDefault: false,
        createdAt: 1000,
        updatedAt: 2000,
      );
      expect(plan.toString(), contains('p1'));
      expect(plan.toString(), contains('BCS'));
    });
  });
}
