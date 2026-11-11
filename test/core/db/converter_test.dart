import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/db/converters.dart';

void main() {
  test('SessionStatusConverter rejects unknown stored string', () {
    const converter = SessionStatusConverter();
    expect(() => converter.fromSql('BAD'), throwsA(isA<ArgumentError>()));
  });

  test('SessionSourceConverter rejects unknown stored string', () {
    const converter = SessionSourceConverter();
    expect(() => converter.fromSql('BAD'), throwsA(isA<ArgumentError>()));
  });

  test('round-trip: SessionStatus running -> RUNNING -> running', () {
    const converter = SessionStatusConverter();
    expect(
      converter.fromSql(converter.toSql(SessionStatus.running)),
      SessionStatus.running,
    );
    expect(
      converter.fromSql(converter.toSql(SessionStatus.paused)),
      SessionStatus.paused,
    );
    expect(
      converter.fromSql(converter.toSql(SessionStatus.completed)),
      SessionStatus.completed,
    );
  });

  test('round-trip: SessionSource timer -> TIMER -> timer', () {
    const converter = SessionSourceConverter();
    expect(
      converter.fromSql(converter.toSql(SessionSource.timer)),
      SessionSource.timer,
    );
    expect(
      converter.fromSql(converter.toSql(SessionSource.manual)),
      SessionSource.manual,
    );
  });
}
