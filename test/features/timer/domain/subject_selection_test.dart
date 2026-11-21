import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/timer/domain/subject_selection.dart';

void main() {
  group('SubjectSelection', () {
    test('equal values are equal and share a hashCode', () {
      const a = SubjectSelection(planId: 'p1', subjectId: 's1');
      const b = SubjectSelection(planId: 'p1', subjectId: 's1');

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('a different subjectId is not equal, including null vs non-null', () {
      const a = SubjectSelection(planId: 'p1', subjectId: 's1');
      const b = SubjectSelection(planId: 'p1', subjectId: 's2');
      const none = SubjectSelection(planId: 'p1');

      expect(a, isNot(equals(b)));
      expect(a, isNot(equals(none)));
      expect(none, isNot(equals(b)));
    });

    test('a different planId is not equal', () {
      const a = SubjectSelection(planId: 'p1', subjectId: 's1');
      const b = SubjectSelection(planId: 'p2', subjectId: 's1');

      expect(a, isNot(equals(b)));
    });

    test('subjectId defaults to null', () {
      const selection = SubjectSelection(planId: 'p1');

      expect(selection.subjectId, isNull);
    });

    test('toString includes both ids', () {
      const selection = SubjectSelection(planId: 'p1', subjectId: 's1');

      expect(selection.toString(), contains('p1'));
      expect(selection.toString(), contains('s1'));
    });
  });
}
