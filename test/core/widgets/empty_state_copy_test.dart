import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/widgets/empty_state_copy.dart';

/// Words that break the supportive, non-competitive tone (T-37).
const List<String> _bannedWords = <String>[
  'behind',
  'rank',
  'ranking',
  'streak',
  'lazy',
  'failed',
  'missed',
  'only',
  'slacking',
  "you haven't",
];

Iterable<String> _allCopy() sync* {
  yield* EmptyStateCopy.all;
  yield EmptyStateCopy.pickerNoMatch('Maths');
}

void main() {
  group('T-37 empty state copy', () {
    test('every string is non-empty', () {
      for (final String value in _allCopy()) {
        expect(value.trim(), isNotEmpty, reason: 'empty copy string');
      }
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('no string contains a banned word (case-insensitive)', () {
      for (final String value in _allCopy()) {
        final String lowered = value.toLowerCase();
        for (final String banned in _bannedWords) {
          expect(
            lowered.contains(banned),
            isFalse,
            reason: '"$value" contains "$banned"',
          );
        }
      }
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('the no-match line keeps the typed query', () {
      expect(EmptyStateCopy.pickerNoMatch('Maths'), contains('Maths'));
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('uses at most one exclamation mark per string', () {
      for (final String value in _allCopy()) {
        expect('!'.allMatches(value).length, lessThanOrEqualTo(1));
      }
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('keeps the required anchors', () {
      expect(EmptyStateCopy.todayIdle, contains('No sessions yet today'));
      expect(EmptyStateCopy.logEmpty, contains('study log is empty'));
      expect(EmptyStateCopy.statsDayToday, contains('today'));
      expect(EmptyStateCopy.statsDayOther, isNot(contains('today')));
      expect(EmptyStateCopy.libraryNoArchived, contains('Archived'));
      expect(EmptyStateCopy.exportNoLogs, 'No sessions to export yet.');
      expect(EmptyStateCopy.tryAgain, 'Try again');
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}
