import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/timer/domain/timer_exceptions.dart';

void main() {
  test('message contains from and action', () {
    const error = InvalidTransitionException(from: 'PAUSED', action: 'pause');
    expect(error.toString(), contains('PAUSED'));
    expect(error.toString(), contains('pause'));
  });
}
