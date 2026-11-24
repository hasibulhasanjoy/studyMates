@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/logs/domain/log_session_item.dart';
import 'package:studymates/features/timer/domain/session.dart';

import '../../../support/log_test_data.dart';

DateTime at(int hour, int minute) => DateTime(2026, 11, 11, hour, minute);

void main() {
  group('T-19 LogSessionItem', () {
    test('a completed session with three segments totals 100 minutes', () {
      final item = testItem(
        session: testSession(
          id: 's1',
          segments: [
            testSegment('g1', at(8, 0), at(8, 40)),
            testSegment('g2', at(9, 0), at(9, 30)),
            testSegment('g3', at(9, 45), at(10, 15)),
          ],
          endedAt: at(10, 15),
        ),
      );

      expect(item.activeDuration, const Duration(minutes: 100));
      expect(item.isIncomplete, isFalse);
      expect(item.countsTowardDayTotal, isTrue);
    });

    test('a RUNNING session with an open last segment is incomplete', () {
      final item = testItem(
        session: testSession(
          id: 's2',
          segments: [
            testSegment('g1', at(8, 0), at(8, 40)),
            testSegment('g2', at(9, 0), null),
          ],
          status: SessionStatus.running,
        ),
      );

      expect(item.isIncomplete, isTrue);
      expect(item.countsTowardDayTotal, isFalse);
    });

    test('a PAUSED session with closed segments but no end is incomplete', () {
      final item = testItem(
        session: testSession(
          id: 's3',
          segments: [testSegment('g1', at(8, 0), at(8, 40))],
          status: SessionStatus.paused,
        ),
      );

      expect(item.isIncomplete, isTrue);
      expect(item.countsTowardDayTotal, isFalse);
    });

    test('COMPLETED without ended_at is incomplete and does not crash', () {
      final item = testItem(
        session: testSession(
          id: 's4',
          segments: [testSegment('g1', at(8, 0), at(8, 40))],
          status: SessionStatus.completed,
        ),
      );

      expect(item.isIncomplete, isTrue);
      expect(item.countsTowardDayTotal, isFalse);
    });

    test('COMPLETED with an open last segment is incomplete', () {
      final item = testItem(
        session: testSession(
          id: 's5',
          segments: [
            testSegment('g1', at(8, 0), at(8, 40)),
            testSegment('g2', at(9, 0), null),
          ],
          endedAt: at(9, 30),
        ),
      );

      expect(item.isIncomplete, isTrue);
      expect(item.countsTowardDayTotal, isFalse);
    });

    test('COMPLETED with no segments is incomplete with zero duration', () {
      final item = testItem(
        session: testSession(
          id: 's6',
          segments: const [],
          startedAt: at(8, 0),
          endedAt: at(9, 0),
        ),
      );

      expect(item.isIncomplete, isTrue);
      expect(item.countsTowardDayTotal, isFalse);
      expect(item.activeDuration, Duration.zero);
      expect(item.segments, isEmpty);
    });

    test('isManual follows the session source', () {
      final manual = testItem(
        session: testSession(
          id: 's7',
          segments: [testSegment('g1', at(8, 0), at(9, 0))],
          endedAt: at(9, 0),
          source: SessionSource.manual,
        ),
      );
      final timed = testItem(
        session: testSession(
          id: 's8',
          segments: [testSegment('g1', at(8, 0), at(9, 0))],
          endedAt: at(9, 0),
        ),
      );

      expect(manual.isManual, isTrue);
      expect(timed.isManual, isFalse);
    });

    test('needsReview is carried through', () {
      final flagged = testItem(
        session: testSession(
          id: 's9',
          segments: [testSegment('g1', at(8, 0), at(9, 0))],
          endedAt: at(9, 0),
          needsReview: true,
        ),
      );
      final clean = testItem(
        session: testSession(
          id: 's10',
          segments: [testSegment('g1', at(8, 0), at(9, 0))],
          endedAt: at(9, 0),
        ),
      );

      expect(flagged.needsReview, isTrue);
      expect(clean.needsReview, isFalse);
    });

    test('plan and subject display data is carried through', () {
      final LogSessionItem item = testItem(
        session: testSession(
          id: 's11',
          segments: [testSegment('g1', at(8, 0), at(9, 0))],
          endedAt: at(9, 0),
        ),
        planName: 'BCS',
        planColorArgb: 0xFF2BB5A0,
        subjectName: 'ইংরেজি',
        subjectColorArgb: 0xFFF2705E,
      );

      expect(item.id, 's11');
      expect(item.planName, 'BCS');
      expect(item.planColorArgb, 0xFF2BB5A0);
      expect(item.subjectName, 'ইংরেজি');
      expect(item.subjectColorArgb, 0xFFF2705E);
      expect(item.segments, hasLength(1));
    });

    test('a session without a subject keeps a null subject name', () {
      final LogSessionItem item = testItem(
        session: testSession(
          id: 's12',
          segments: [testSegment('g1', at(8, 0), at(9, 0))],
          endedAt: at(9, 0),
          subjectId: null,
        ),
        subjectName: null,
      );

      expect(item.subjectName, isNull);
      expect(item.subjectColorArgb, isNull);
    });
  });
}
