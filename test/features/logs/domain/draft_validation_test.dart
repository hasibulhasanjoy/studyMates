import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/logs/domain/draft_validation.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/session_draft.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../support/tz_zone_rules.dart';

int at(int hour, int minute) =>
    DateTime(2026, 11, 10, hour, minute).millisecondsSinceEpoch;

int get now => at(12, 0);

SessionDraft _draft(List<DraftSegment> segments, {String? note}) {
  return SessionDraft(
    sessionId: 's1',
    planId: 'p1',
    subjectId: 'sub1',
    note: note,
    segments: segments,
  );
}

DraftSegment _segment(
  String key,
  int startHour,
  int startMinute,
  int endHour,
  int endMinute,
) {
  return DraftSegment(
    key: key,
    startMs: at(startHour, startMinute),
    endMs: at(endHour, endMinute),
  );
}

void main() {
  late TzZoneRules utc;
  const DateOnly date10Nov = DateOnly(2026, 11, 10);

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  test('a valid draft has no issues', () {
    final List<DraftIssue> issues = validateDraft(
      draft: _draft(<DraftSegment>[
        _segment('a', 8, 0, 8, 40),
        _segment('b', 9, 10, 10, 0),
      ]),
      nowMs: now,
    );
    expect(issues, isEmpty);
  });

  test('end equal to start is E_END_BEFORE_START on that segment', () {
    final List<DraftIssue> issues = validateDraft(
      draft: _draft(<DraftSegment>[_segment('a', 8, 0, 8, 0)]),
      nowMs: now,
    );
    expect(issues, hasLength(1));
    expect(issues.single.code, 'E_END_BEFORE_START');
    expect(issues.single.message, 'End time must be after start time.');
    expect(issues.single.segmentKey, 'a');
  });

  test('end before start is E_END_BEFORE_START', () {
    final List<DraftIssue> issues = validateDraft(
      draft: _draft(<DraftSegment>[_segment('a', 8, 40, 8, 0)]),
      nowMs: now,
    );
    expect(issues.single.code, 'E_END_BEFORE_START');
  });

  test('a time after now is E_FUTURE with the exact message', () {
    final List<DraftIssue> issues = validateDraft(
      draft: _draft(<DraftSegment>[_segment('a', 11, 30, 12, 30)]),
      nowMs: now,
    );
    expect(issues.single.code, 'E_FUTURE');
    expect(issues.single.message, 'Time cannot be in the future.');
    expect(issues.single.segmentKey, 'a');
  });

  test('a time equal to now is allowed', () {
    expect(
      validateDraft(
        draft: _draft(<DraftSegment>[_segment('a', 11, 30, 12, 0)]),
        nowMs: now,
      ),
      isEmpty,
    );
  });

  test('overlapping segments report E_SEGMENT_ORDER on the later row', () {
    final List<DraftIssue> issues = validateDraft(
      draft: _draft(<DraftSegment>[
        _segment('a', 8, 0, 9, 0),
        _segment('b', 8, 30, 10, 0),
      ]),
      nowMs: now,
    );
    expect(issues, hasLength(1));
    expect(issues.single.code, 'E_SEGMENT_ORDER');
    expect(issues.single.segmentKey, 'b');
    expect(
      issues.single.message,
      'Segments must be in order and must not overlap, '
      'and only the last one can be open.',
    );
  });

  test('touching segments do not overlap', () {
    expect(
      validateDraft(
        draft: _draft(<DraftSegment>[
          _segment('a', 8, 0, 8, 40),
          _segment('b', 8, 40, 9, 10),
        ]),
        nowMs: now,
      ),
      isEmpty,
    );
  });

  test('an empty draft is E_NO_TIME at session level', () {
    final List<DraftIssue> issues = validateDraft(
      draft: _draft(const <DraftSegment>[]),
      nowMs: now,
    );
    expect(issues.single.code, 'E_NO_TIME');
    expect(issues.single.message,
        'The session must keep some studied time.');
    expect(issues.single.segmentKey, isNull);
    expect(issues.single.isSessionLevel, isTrue);
  });

  test('every bad segment gets its own issue', () {
    final List<DraftIssue> issues = validateDraft(
      draft: _draft(<DraftSegment>[
        _segment('a', 8, 0, 8, 0),
        _segment('b', 9, 0, 9, 0),
      ]),
      nowMs: now,
    );
    expect(issues, hasLength(2));
    expect(issues.map((DraftIssue i) => i.segmentKey), <String>['a', 'b']);
  });

  test('a note over 280 characters is a session-level issue', () {
    final List<DraftIssue> issues = validateDraft(
      draft: _draft(<DraftSegment>[_segment('a', 8, 0, 8, 40)],
          note: 'x' * 281),
      nowMs: now,
    );
    expect(issues.single.code, 'E_NOTE_TOO_LONG');
    expect(issues.single.message, 'Note must be 280 characters or fewer.');
    expect(issues.single.segmentKey, isNull);
  });

  test('a 280 character note is allowed', () {
    expect(
      validateDraft(
        draft: _draft(<DraftSegment>[_segment('a', 8, 0, 8, 40)],
            note: 'x' * 280),
        nowMs: now,
      ),
      isEmpty,
    );
  });

  group('buildOverlapIssue', () {
    test('renders the T-05 message shape', () {
      final ZoneRules zone = utc;
      final int start = zone.fromWallClock(date10Nov, 9 * 60);
      final int end = zone.fromWallClock(date10Nov, 10 * 60);
      final DraftIssue issue = buildOverlapIssue(
        OccupiedRange(
          sessionId: 'other',
          startedAt: start,
          endedAt: end,
        ),
        nowMs: now,
        zone: zone,
      );
      expect(
        issue.message,
        'This overlaps your session on Tue 10 Nov, 9:00 AM-10:00 AM.',
      );
    });

    test('an active range uses now as its end', () {
      final ZoneRules zone = utc;
      final int start = zone.fromWallClock(date10Nov, 11 * 60);
      final DraftIssue issue = buildOverlapIssue(
        OccupiedRange(sessionId: 'active', startedAt: start, endedAt: null),
        nowMs: zone.fromWallClock(date10Nov, 11 * 60 + 30),
        zone: zone,
      );
      expect(
        issue.message,
        'This overlaps your session on Tue 10 Nov, 11:00 AM-11:30 AM.',
      );
    });
  });
}
