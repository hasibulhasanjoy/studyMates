import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/time/clock.dart';

void main() {
  test(
    'systemClock returns a value within a few seconds of DateTime.now UTC',
    () {
      final before = DateTime.now().toUtc().millisecondsSinceEpoch;
      final value = systemClock();
      final after = DateTime.now().toUtc().millisecondsSinceEpoch;

      expect(value, greaterThanOrEqualTo(before - 2000));
      expect(value, lessThanOrEqualTo(after + 2000));
      expect(
        (value - DateTime.now().toUtc().millisecondsSinceEpoch).abs(),
        lessThan(5000),
      );
    },
  );
}
