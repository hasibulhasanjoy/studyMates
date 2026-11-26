@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/filters/domain/session_filter.dart';

import '../../../support/tz_zone_rules.dart';

int utcMs(int year, int month, int day, [int hour = 0, int minute = 0]) {
  return DateTime.utc(year, month, day, hour, minute).millisecondsSinceEpoch;
}

/// A date-only local [DateTime], as the UI's date pickers return.
DateTime date(int year, int month, int day) => DateTime(year, month, day);

void main() {
  late ZoneRules utc;
  late ZoneRules dhaka;
  late ZoneRules newYork;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
    dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
    newYork = TzZoneRules(tz.getLocation('America/New_York'));
  });

  group('T-33 SessionFilter transitions', () {
    test('selecting a subject clears the plan', () {
      final SessionFilter filter = SessionFilter().withPlan('bcs');
      expect(filter.planId, 'bcs');
      expect(filter.subjectId, isNull);

      final SessionFilter subject = filter.withSubject('english');
      expect(subject.planId, isNull);
      expect(subject.subjectId, 'english');
    });

    test('selecting a plan clears the subject', () {
      final SessionFilter filter = SessionFilter().withSubject('english');
      final SessionFilter plan = filter.withPlan('bcs');

      expect(plan.planId, 'bcs');
      expect(plan.subjectId, isNull);
    });

    test('scope transitions keep the date range', () {
      final SessionFilter filter = SessionFilter()
          .withDateRange(date(2026, 11, 10), date(2026, 11, 11));

      final SessionFilter planned = filter.withPlan('bcs');
      expect(planned.fromDay, date(2026, 11, 10));
      expect(planned.toDay, date(2026, 11, 11));
      expect(planned.planId, 'bcs');

      final SessionFilter subject = filter.withSubject('english');
      expect(subject.fromDay, date(2026, 11, 10));
      expect(subject.toDay, date(2026, 11, 11));

      expect(planned.withoutScope().hasScope, isFalse);
      expect(planned.withoutScope().fromDay, date(2026, 11, 10));
    });

    test('date transitions keep the scope', () {
      final SessionFilter filter = SessionFilter().withSubject('english');
      final SessionFilter ranged = filter.withDateRange(
        date(2026, 11, 6),
        date(2026, 11, 12),
      );

      expect(ranged.subjectId, 'english');
      expect(ranged.hasDateRange, isTrue);
      expect(ranged.withoutDateRange().subjectId, 'english');
      expect(ranged.withoutDateRange().hasDateRange, isFalse);
    });

    test('isEmpty, hasScope and hasDateRange describe the state', () {
      final SessionFilter empty = SessionFilter();
      expect(empty.isEmpty, isTrue);
      expect(empty.hasScope, isFalse);
      expect(empty.hasDateRange, isFalse);

      final SessionFilter plan = SessionFilter().withPlan('bcs');
      expect(plan.isEmpty, isFalse);
      expect(plan.hasScope, isTrue);

      final SessionFilter ranged = SessionFilter().withDateRange(
        date(2026, 11, 10),
        date(2026, 11, 10),
      );
      expect(ranged.isEmpty, isFalse);
      expect(ranged.hasScope, isFalse);
      expect(ranged.hasDateRange, isTrue);
    });
  });

  group('T-33 SessionFilter validation', () {
    test('plan and subject cannot both be set', () {
      expect(
        () => SessionFilter(planId: 'bcs', subjectId: 'english'),
        throwsA(isA<AssertionError>()),
      );
    });

    test('fromDay and toDay must be set together', () {
      expect(
        () => SessionFilter(fromDay: date(2026, 11, 10)),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => SessionFilter(toDay: date(2026, 11, 10)),
        throwsA(isA<AssertionError>()),
      );
    });

    test('fromDay cannot be after toDay', () {
      expect(
        () => SessionFilter(
          fromDay: date(2026, 11, 11),
          toDay: date(2026, 11, 10),
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('T-33 SessionFilter equality', () {
    test('equal fields, equal filters and hashes', () {
      final SessionFilter a = SessionFilter(
        planId: 'bcs',
        fromDay: date(2026, 11, 10),
        toDay: date(2026, 11, 11),
      );
      final SessionFilter b = SessionFilter(
        planId: 'bcs',
        fromDay: date(2026, 11, 10),
        toDay: date(2026, 11, 11),
      );
      final SessionFilter c = SessionFilter(planId: 'bcs');

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
      expect(a, isNot(SessionFilter(subjectId: 'english')));
    });

    test('a time of day is dropped, so the same day compares equal', () {
      final SessionFilter withTime = SessionFilter(
        fromDay: DateTime(2026, 11, 10, 23, 45, 12),
        toDay: DateTime(2026, 11, 11, 6, 0),
      );
      final SessionFilter dateOnly = SessionFilter(
        fromDay: date(2026, 11, 10),
        toDay: date(2026, 11, 11),
      );

      expect(withTime, dateOnly);
      expect(withTime.fromDay, date(2026, 11, 10));
      expect(withTime.toDay, date(2026, 11, 11));
    });

    test('SessionCriteria.none is empty and equals explicit nulls', () {
      expect(SessionCriteria.none.isEmpty, isTrue);
      expect(SessionCriteria.none, const SessionCriteria());
      expect(SessionCriteria.none.hashCode, const SessionCriteria().hashCode);
    });
  });

  group('T-33 SessionFilter.toCriteria', () {
    test('one study day with day start 00:00 is [Tue 00:00, Wed 00:00)', () {
      final SessionCriteria criteria = SessionFilter(
        fromDay: date(2026, 11, 10),
        toDay: date(2026, 11, 10),
      ).toCriteria(dayStartMinutes: 0, zone: utc);

      expect(criteria.startedFromMs, utcMs(2026, 11, 10));
      expect(criteria.startedToMsExclusive, utcMs(2026, 11, 11));
      expect(criteria.planId, isNull);
      expect(criteria.subjectId, isNull);
    });

    test('one study day with day start 04:00 is [Tue 04:00, Wed 04:00)', () {
      final SessionCriteria criteria = SessionFilter(
        fromDay: date(2026, 11, 10),
        toDay: date(2026, 11, 10),
      ).toCriteria(dayStartMinutes: 240, zone: utc);

      expect(criteria.startedFromMs, utcMs(2026, 11, 10, 4));
      expect(criteria.startedToMsExclusive, utcMs(2026, 11, 11, 4));
    });

    test('a multi-day range covers every study day inclusively', () {
      final SessionCriteria criteria = SessionFilter(
        fromDay: date(2026, 11, 10),
        toDay: date(2026, 11, 12),
      ).toCriteria(dayStartMinutes: 0, zone: utc);

      expect(criteria.startedFromMs, utcMs(2026, 11, 10));
      expect(criteria.startedToMsExclusive, utcMs(2026, 11, 13));
    });

    test('no date range leaves both instant bounds null', () {
      final SessionCriteria criteria = SessionFilter(
        subjectId: 'english',
      ).toCriteria(dayStartMinutes: 240, zone: utc);

      expect(criteria.subjectId, 'english');
      expect(criteria.startedFromMs, isNull);
      expect(criteria.startedToMsExclusive, isNull);
    });

    test('the scope is carried through unchanged', () {
      final SessionCriteria plan = SessionFilter(
        planId: 'bcs',
      ).toCriteria(dayStartMinutes: 0, zone: utc);
      expect(plan.planId, 'bcs');
      expect(plan.subjectId, isNull);

      final SessionCriteria subject = SessionFilter(
        subjectId: 'english',
      ).toCriteria(dayStartMinutes: 0, zone: utc);
      expect(subject.planId, isNull);
      expect(subject.subjectId, 'english');
    });

    test('a non-UTC zone converts from its local midnight', () {
      // Dhaka is UTC+6 all year.
      final SessionCriteria criteria = SessionFilter(
        fromDay: date(2026, 11, 10),
        toDay: date(2026, 11, 10),
      ).toCriteria(dayStartMinutes: 0, zone: dhaka);

      expect(criteria.startedFromMs, utcMs(2026, 11, 9, 18));
      expect(criteria.startedToMsExclusive, utcMs(2026, 11, 10, 18));
    });

    test('a daylight-saving day keeps its true 25-hour length', () {
      final SessionCriteria criteria = SessionFilter(
        fromDay: date(2026, 11, 1),
        toDay: date(2026, 11, 1),
      ).toCriteria(dayStartMinutes: 0, zone: newYork);

      // Midnight EDT (UTC-4) to midnight EST (UTC-5).
      expect(criteria.startedFromMs, utcMs(2026, 11, 1, 4));
      expect(criteria.startedToMsExclusive, utcMs(2026, 11, 2, 5));
      expect(
        criteria.startedToMsExclusive! - criteria.startedFromMs!,
        const Duration(hours: 25).inMilliseconds,
      );
    });
  });
}
