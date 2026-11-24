@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/logs/domain/log_grouper.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../support/log_test_data.dart';
import '../../../support/tz_zone_rules.dart';

/// An exact UTC instant on the given 2026 date.
DateTime utcAt(
  int month,
  int day,
  int hour,
  int minute, [
  int second = 0,
  int ms = 0,
]) => DateTime.utc(2026, month, day, hour, minute, second, ms);

List<LogDayGroup> groupItems(
  List<LogSessionItem> items, {
  required ZoneRules zone,
  int dayStart = 240,
  bool hasMore = false,
}) {
  return LogGrouper.group(
    items,
    dayStartMinutes: dayStart,
    zone: zone,
    hasMore: hasMore,
  );
}

List<String> datesOf(List<LogDayGroup> groups) => [
  for (final LogDayGroup group in groups) group.studyDay.toString(),
];

void main() {
  late TzZoneRules utc;
  late TzZoneRules dhaka;
  late TzZoneRules newYork;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
    dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
    newYork = TzZoneRules(tz.getLocation('America/New_York'));
  });

  group('T-19 LogGrouper', () {
    test('empty input gives no groups', () {
      expect(groupItems(const <LogSessionItem>[], zone: utc), isEmpty);
    });

    test('day start 00:00 splits Mon 23:00 and Tue 10:00 correctly', () {
      final LogSessionItem late = testCompletedItem(
        id: 'mon-late',
        start: utcAt(11, 9, 23, 0),
        end: utcAt(11, 10, 1, 30),
      );
      final LogSessionItem morning = testCompletedItem(
        id: 'tue-morning',
        start: utcAt(11, 10, 10, 0),
        end: utcAt(11, 10, 11, 0),
      );

      final List<LogDayGroup> groups = groupItems(
        [late, morning],
        dayStart: 0,
        zone: utc,
      );

      expect(datesOf(groups), ['2026-11-10', '2026-11-09']);
      expect(groups[0].items.single.id, 'tue-morning');
      expect(groups[0].total, const Duration(hours: 1));
      expect(groups[1].items.single.id, 'mon-late');
      expect(groups[1].total, const Duration(hours: 2, minutes: 30));
    });

    test('day start 04:00 follows the §11 table', () {
      final LogSessionItem first = testCompletedItem(
        id: 'tue-2300',
        start: utcAt(11, 10, 23, 0),
        end: utcAt(11, 11, 1, 30),
      );
      final LogSessionItem second = testCompletedItem(
        id: 'tue-0300',
        start: utcAt(11, 11, 3, 0),
        end: utcAt(11, 11, 5, 0),
      );
      final LogSessionItem third = testCompletedItem(
        id: 'wed-0430',
        start: utcAt(11, 11, 4, 30),
        end: utcAt(11, 11, 6, 0),
      );

      final List<LogDayGroup> groups = groupItems([
        first,
        second,
        third,
      ], zone: utc);

      expect(datesOf(groups), ['2026-11-11', '2026-11-10']);
      expect(groups[0].items.single.id, 'wed-0430');
      expect(groups[0].total, const Duration(minutes: 90));
      expect(groups[1].items.map((LogSessionItem i) => i.id).toList(), [
        'tue-0300',
        'tue-2300',
      ]);
      expect(groups[1].total, const Duration(minutes: 270));
    });

    test('DONE 1: with day start 04:00 a 01:30 AM session belongs to the '
        'previous day', () {
      final LogSessionItem item = testCompletedItem(
        id: 'early',
        // Wednesday 11 Nov 2026, 01:30 local.
        start: utcAt(11, 11, 1, 30),
        end: utcAt(11, 11, 2, 0),
      );

      final List<LogDayGroup> groups = groupItems([item], zone: utc);

      expect(groups, hasLength(1));
      expect(groups.single.studyDay, const DateOnly(2026, 11, 10));
      expect(groups.single.items.single.id, 'early');
    });

    test('DONE 2: a session crossing the day boundary appears exactly once, '
        'under its start day', () {
      final LogSessionItem crossing = testCompletedItem(
        id: 'crossing',
        start: utcAt(11, 9, 23, 0),
        end: utcAt(11, 10, 1, 30),
      );
      final LogSessionItem other = testCompletedItem(
        id: 'other',
        start: utcAt(11, 10, 10, 0),
        end: utcAt(11, 10, 11, 0),
      );

      final List<LogDayGroup> groups = groupItems(
        [crossing, other],
        dayStart: 240,
        zone: utc,
      );

      final List<LogSessionItem> all = [
        for (final LogDayGroup group in groups) ...group.items,
      ];
      expect(all, hasLength(2));
      expect(all.where((LogSessionItem i) => i.id == 'crossing'), hasLength(1));
      final LogDayGroup monday = groups.singleWhere(
        (LogDayGroup g) => g.studyDay == const DateOnly(2026, 11, 9),
      );
      expect(monday.items.single.id, 'crossing');
    });

    test('a session starting exactly at 04:00 starts the new day, one '
        'millisecond earlier does not', () {
      final LogSessionItem exactly = testCompletedItem(
        id: 'exactly',
        start: utcAt(11, 11, 4, 0),
        end: utcAt(11, 11, 5, 0),
      );
      final LogSessionItem earlier = testCompletedItem(
        id: 'earlier',
        start: utcAt(11, 11, 3, 59, 59, 999),
        end: utcAt(11, 11, 4, 30),
      );

      final List<LogDayGroup> groups = groupItems([
        exactly,
        earlier,
      ], zone: utc);

      expect(datesOf(groups), ['2026-11-11', '2026-11-10']);
      expect(groups[0].items.single.id, 'exactly');
      expect(groups[1].items.single.id, 'earlier');
    });

    test('changing day_start_minutes regroups the same rows', () {
      // Local 01:30 on 11 Nov: the previous study day with a 04:00 start,
      // the same day with a 00:00 start.
      final LogSessionItem item = testCompletedItem(
        id: 'early',
        start: utcAt(11, 11, 1, 30),
        end: utcAt(11, 11, 2, 0),
      );

      final List<LogDayGroup> midnight = groupItems(
        [item],
        dayStart: 0,
        zone: utc,
      );
      final List<LogDayGroup> fourAm = groupItems(
        [item],
        dayStart: 240,
        zone: utc,
      );

      expect(midnight.single.studyDay, const DateOnly(2026, 11, 11));
      expect(fourAm.single.studyDay, const DateOnly(2026, 11, 10));
    });

    test('an incomplete session is listed but excluded from the day total', () {
      final LogSessionItem complete = testCompletedItem(
        id: 'complete',
        start: utcAt(11, 11, 8, 0),
        end: utcAt(11, 11, 9, 0),
      );
      final LogSessionItem running = testRunningItem(
        id: 'running',
        start: utcAt(11, 11, 10, 0),
      );

      final List<LogDayGroup> groups = groupItems([
        complete,
        running,
      ], zone: utc);

      expect(groups.single.items, hasLength(2));
      expect(groups.single.total, const Duration(hours: 1));
    });

    test('a group holding only an incomplete session has a zero total', () {
      final LogSessionItem running = testRunningItem(
        id: 'running',
        start: utcAt(11, 11, 10, 0),
      );

      final List<LogDayGroup> groups = groupItems([running], zone: utc);

      expect(groups.single.total, Duration.zero);
      expect(groups.single.items.single.id, 'running');
    });

    test('groups and rows are newest first, ties broken by id descending', () {
      final LogSessionItem older = testCompletedItem(
        id: 'a-older',
        start: utcAt(11, 10, 8, 0),
        end: utcAt(11, 10, 9, 0),
      );
      final LogSessionItem tieA = testCompletedItem(
        id: 'b-tie',
        start: utcAt(11, 11, 8, 0),
        end: utcAt(11, 11, 9, 0),
      );
      final LogSessionItem tieB = testCompletedItem(
        id: 'c-tie',
        start: utcAt(11, 11, 8, 0),
        end: utcAt(11, 11, 9, 0),
      );
      final LogSessionItem newest = testCompletedItem(
        id: 'a-newest',
        start: utcAt(11, 11, 9, 0),
        end: utcAt(11, 11, 10, 0),
      );

      final List<LogDayGroup> groups = groupItems([
        older,
        tieA,
        tieB,
        newest,
      ], zone: utc);

      expect(datesOf(groups), ['2026-11-11', '2026-11-10']);
      expect(groups[0].items.map((LogSessionItem i) => i.id).toList(), [
        'a-newest',
        'c-tie',
        'b-tie',
      ]);
      expect(groups[1].items.single.id, 'a-older');
    });

    test('hasMore keeps every group when the page is the last one', () {
      final LogSessionItem day1 = testCompletedItem(
        id: 'day1',
        start: utcAt(11, 10, 8, 0),
        end: utcAt(11, 10, 9, 0),
      );
      final LogSessionItem day2 = testCompletedItem(
        id: 'day2',
        start: utcAt(11, 11, 8, 0),
        end: utcAt(11, 11, 9, 0),
      );

      final List<LogDayGroup> groups = groupItems(
        [day1, day2],
        zone: utc,
        hasMore: false,
      );

      expect(datesOf(groups), ['2026-11-11', '2026-11-10']);
    });

    test('hasMore drops the oldest (possibly incomplete) group', () {
      final LogSessionItem day1 = testCompletedItem(
        id: 'day1',
        start: utcAt(11, 10, 8, 0),
        end: utcAt(11, 10, 9, 0),
      );
      final LogSessionItem day2 = testCompletedItem(
        id: 'day2',
        start: utcAt(11, 11, 8, 0),
        end: utcAt(11, 11, 9, 0),
      );

      final List<LogDayGroup> groups = groupItems(
        [day1, day2],
        zone: utc,
        hasMore: true,
      );

      expect(datesOf(groups), ['2026-11-11']);
    });

    test('hasMore with a single group leaves nothing to display', () {
      final LogSessionItem only = testCompletedItem(
        id: 'only',
        start: utcAt(11, 11, 8, 0),
        end: utcAt(11, 11, 9, 0),
      );

      final List<LogDayGroup> groups = groupItems(
        [only],
        zone: utc,
        hasMore: true,
      );

      expect(groups, isEmpty);
    });

    test('a non-UTC zone shifts the study day (Dhaka +06:00)', () {
      // 19:30 UTC is 01:30 on 11 Nov in Dhaka: the previous study day.
      final LogSessionItem early = testCompletedItem(
        id: 'dhaka-early',
        start: DateTime.utc(2026, 11, 10, 19, 30),
        end: DateTime.utc(2026, 11, 10, 20, 0),
      );
      // 22:30 UTC is 04:30 on 11 Nov in Dhaka: the new study day.
      final LogSessionItem late = testCompletedItem(
        id: 'dhaka-late',
        start: DateTime.utc(2026, 11, 10, 22, 30),
        end: DateTime.utc(2026, 11, 10, 23, 0),
      );

      final List<LogDayGroup> groups = groupItems([early, late], zone: dhaka);

      expect(datesOf(groups), ['2026-11-11', '2026-11-10']);
      expect(groups[0].items.single.id, 'dhaka-late');
      expect(groups[1].items.single.id, 'dhaka-early');

      // The same instants are one UTC day, proving the zone is used.
      final List<LogDayGroup> inUtc = groupItems([early, late], zone: utc);
      expect(datesOf(inUtc), ['2026-11-10']);
    });

    test('a daylight-saving fall-back day still groups by the shifted wall '
        'clock', () {
      // America/New_York falls back on 1 Nov 2026 at 02:00. Both 01:30 EDT
      // and 03:30 EST are still before 04:00, so both belong to the study
      // day of 31 Oct; 04:30 EST starts the study day of 1 Nov.
      final tz.Location ny = tz.getLocation('America/New_York');
      final DateTime beforeFallBack = DateTime.fromMillisecondsSinceEpoch(
        tz.TZDateTime(ny, 2026, 11, 1, 1, 30).millisecondsSinceEpoch,
        isUtc: true,
      );
      final DateTime afterFallBack = DateTime.fromMillisecondsSinceEpoch(
        tz.TZDateTime(ny, 2026, 11, 1, 3, 30).millisecondsSinceEpoch,
        isUtc: true,
      );
      final DateTime newDay = DateTime.fromMillisecondsSinceEpoch(
        tz.TZDateTime(ny, 2026, 11, 1, 4, 30).millisecondsSinceEpoch,
        isUtc: true,
      );

      final LogSessionItem late = testCompletedItem(
        id: 'late',
        start: beforeFallBack,
        end: beforeFallBack.add(const Duration(minutes: 30)),
      );
      final LogSessionItem morning = testCompletedItem(
        id: 'morning',
        start: afterFallBack,
        end: afterFallBack.add(const Duration(hours: 1)),
      );
      final LogSessionItem nextDay = testCompletedItem(
        id: 'next-day',
        start: newDay,
        end: newDay.add(const Duration(minutes: 45)),
      );

      final List<LogDayGroup> groups = groupItems([
        late,
        morning,
        nextDay,
      ], zone: newYork);

      expect(datesOf(groups), ['2026-11-01', '2026-10-31']);
      expect(groups[0].items.single.id, 'next-day');
      expect(groups[1].items.map((LogSessionItem i) => i.id).toList(), [
        'morning',
        'late',
      ]);
      expect(groups[1].total, const Duration(minutes: 90));
    });

    test('grouping 5000 rows stays well under one second', () {
      final DateTime base = DateTime.utc(2026, 1, 1, 8);
      final List<LogSessionItem> items = [
        for (int i = 0; i < 5000; i++)
          testCompletedItem(
            id: 's$i',
            start: base.add(Duration(minutes: 30 * i)),
            end: base.add(Duration(minutes: 30 * i + 20)),
          ),
      ];

      final Stopwatch watch = Stopwatch()..start();
      final List<LogDayGroup> groups = groupItems(items, zone: utc);
      watch.stop();

      expect(groups, isNotEmpty);
      expect(watch.elapsedMilliseconds, lessThan(1000));
    });
  });
}
