import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/features/timer/domain/greeting.dart';

void main() {
  group('greetingFor', () {
    test(
      'hour 4 -> Good evening',
      () => expect(greetingFor(DateTime(2026, 11, 11, 4, 0)), 'Good evening'),
    );
    test(
      'hour 5 -> Good morning',
      () => expect(greetingFor(DateTime(2026, 11, 11, 5, 0)), 'Good morning'),
    );
    test(
      'hour 11 -> Good morning',
      () => expect(greetingFor(DateTime(2026, 11, 11, 11, 59)), 'Good morning'),
    );
    test(
      'hour 12 -> Good afternoon',
      () =>
          expect(greetingFor(DateTime(2026, 11, 11, 12, 0)), 'Good afternoon'),
    );
    test(
      'hour 16 -> Good afternoon',
      () =>
          expect(greetingFor(DateTime(2026, 11, 11, 16, 59)), 'Good afternoon'),
    );
    test(
      'hour 17 -> Good evening',
      () => expect(greetingFor(DateTime(2026, 11, 11, 17, 0)), 'Good evening'),
    );
    test(
      'hour 23 -> Good evening',
      () => expect(greetingFor(DateTime(2026, 11, 11, 23, 0)), 'Good evening'),
    );
    test(
      'hour 0 -> Good evening',
      () => expect(greetingFor(DateTime(2026, 11, 11, 0, 0)), 'Good evening'),
    );
  });
}
