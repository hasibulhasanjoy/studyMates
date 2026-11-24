@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/logs/presentation/log_formatters.dart';
import 'package:studymates/features/timer/domain/session.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../support/log_test_data.dart';
import '../../../support/tz_zone_rules.dart';

int utcMs(int month, int day, int hour, int minute) =>
    DateTime.utc(2026, month, day, hour, minute).millisecondsSinceEpoch;

void main() {
  late TzZoneRules utc;
  late TzZoneRules dhaka;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
    dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
  });

  group('T-19 Log formatters', () {
    test('row title is Plan › Subject', () {
      final LogSessionItem item = testItem(
        session: testCompletedItem(
          id: 's1',
          start: DateTime.utc(2026, 11, 10, 8, 0),
          end: DateTime.utc(2026, 11, 10, 9, 0),
        ).session,
        planName: 'BCS',
        subjectName: 'English',
      );

      expect(formatRowTitle(item), 'BCS \u203A English');
    });

    test('row title is just the plan when there is no subject', () {
      final Session session = testCompletedItem(
        id: 's1',
        start: DateTime.utc(2026, 11, 10, 8, 0),
        end: DateTime.utc(2026, 11, 10, 9, 0),
      ).session;

      expect(
        formatRowTitle(
          testItem(session: session, planName: 'BCS', subjectName: null),
        ),
        'BCS',
      );
      expect(
        formatRowTitle(
          testItem(session: session, planName: 'BCS', subjectName: ''),
        ),
        'BCS',
      );
    });

    test('time range uses the device wall clock and 12-hour AM/PM', () {
      expect(
        formatTimeRange(utcMs(11, 10, 8, 0), utcMs(11, 10, 10, 15), utc),
        '8:00 AM \u2013 10:15 AM',
      );
      // 22:30 UTC is 04:30 the next day in Dhaka.
      expect(
        formatTimeRange(utcMs(11, 10, 22, 30), utcMs(11, 10, 23, 30), dhaka),
        '4:30 AM \u2013 5:30 AM',
      );
    });

    test('noon and midnight are formatted correctly', () {
      expect(
        formatTimeRange(utcMs(11, 10, 0, 5), utcMs(11, 10, 12, 0), utc),
        '12:05 AM \u2013 12:00 PM',
      );
    });

    test('a missing end renders an open range', () {
      expect(
        formatTimeRange(utcMs(11, 10, 8, 0), null, utc),
        '8:00 AM \u2013 \u2026',
      );
    });

    test('a completed row shows the range and the active duration', () {
      final LogSessionItem item = testCompletedItem(
        id: 's1',
        start: DateTime.utc(2026, 11, 10, 8, 0),
        end: DateTime.utc(2026, 11, 10, 10, 15),
      );

      expect(
        formatRowSubtitle(item, utc),
        '8:00 AM \u2013 10:15 AM \u00B7 2h 15m',
      );
    });

    test('a row with pauses shows the full span but only active time', () {
      final LogSessionItem item = testItem(
        session: testSession(
          id: 'paused',
          segments: [
            testSegment(
              'seg-1',
              DateTime.utc(2026, 11, 10, 8, 0),
              DateTime.utc(2026, 11, 10, 8, 40),
            ),
            testSegment(
              'seg-2',
              DateTime.utc(2026, 11, 10, 9, 10),
              DateTime.utc(2026, 11, 10, 10, 0),
            ),
          ],
          startedAt: DateTime.utc(2026, 11, 10, 8, 0),
          endedAt: DateTime.utc(2026, 11, 10, 10, 0),
        ),
      );

      expect(
        formatRowSubtitle(item, utc),
        '8:00 AM \u2013 10:00 AM \u00B7 1h 30m',
      );
    });

    test('incomplete rows show the open range and no duration', () {
      final LogSessionItem running = testRunningItem(
        id: 'running',
        start: DateTime.utc(2026, 11, 10, 8, 0),
      );
      expect(formatRowSubtitle(running, utc), '8:00 AM \u2013 \u2026');

      // A completed session that lost its end time is incomplete too.
      final LogSessionItem missingEnd = testItem(
        session: testSession(
          id: 'missing-end',
          startedAt: DateTime.utc(2026, 11, 10, 9, 0),
          segments: [
            testSegment(
              'seg-1',
              DateTime.utc(2026, 11, 10, 9, 0),
              DateTime.utc(2026, 11, 10, 9, 30),
            ),
          ],
        ),
      );
      expect(formatRowSubtitle(missingEnd, utc), '9:00 AM \u2013 \u2026');
    });

    test('day header says Today and Yesterday relative to the study day', () {
      const DateOnly today = DateOnly(2026, 11, 10);

      expect(formatDayHeader(today, today), 'Today');
      expect(formatDayHeader(const DateOnly(2026, 11, 9), today), 'Yesterday');
    });

    test('older days in the same year show the weekday and date', () {
      const DateOnly today = DateOnly(2026, 11, 10);

      expect(formatDayHeader(const DateOnly(2026, 11, 4), today), 'Wed, 4 Nov');
      // A future study day is still formatted, never called Today.
      expect(
        formatDayHeader(const DateOnly(2026, 11, 12), today),
        'Thu, 12 Nov',
      );
    });

    test('a day in another year includes the year', () {
      expect(
        formatDayHeader(
          const DateOnly(2025, 12, 30),
          const DateOnly(2026, 1, 2),
        ),
        'Tue, 30 Dec 2025',
      );
      // Yesterday across New Year still means yesterday, not a dated header.
      expect(
        formatDayHeader(
          const DateOnly(2025, 12, 31),
          const DateOnly(2026, 1, 1),
        ),
        'Yesterday',
      );
    });

    test('separators are the exact characters from the UI spec', () {
      expect(kLogBreadcrumbSeparator, '\u203A');
      expect(kLogRangeSeparator, '\u2013');
      expect(kLogDetailSeparator, '\u00B7');
      expect(kLogOpenEnd, '\u2026');
    });
  });
}
