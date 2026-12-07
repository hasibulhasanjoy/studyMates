import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymate/features/timer/domain/segment.dart';
import 'package:studymate/features/timer/domain/session.dart';
import 'package:studymate/features/timer/domain/session_validator.dart';
import 'package:studymate/features/timer/domain/validation_error.dart';

import '../../../../test/support/tz_zone_rules.dart';

/// UTC epoch ms helper on 2026-11-10 (a Tuesday).
int at(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 11, 10, hour, minute, second).millisecondsSinceEpoch;

const int kDay = 24 * 60 * 60 * 1000;

Segment seg(String id, int start, int? end) =>
    Segment(id: id, startAt: start, endAt: end);

Session otherSession({
  required String id,
  required int startedAt,
  int? endedAt,
  List<Segment>? segments,
}) {
  return Session(
    id: id,
    planId: 'p1',
    subjectId: null,
    startedAt: startedAt,
    endedAt: endedAt,
    status: endedAt == null ? SessionStatus.running : SessionStatus.completed,
    source: SessionSource.timer,
    note: null,
    needsReview: false,
    createdAt: startedAt,
    updatedAt: startedAt,
    segments:
        segments ??
        <Segment>[Segment(id: 'seg-$id', startAt: startedAt, endAt: endedAt)],
  );
}

void main() {
  late SessionValidator utcValidator;
  late SessionValidator dhakaValidator;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utcValidator = SessionValidator(TzZoneRules(tz.UTC));
    dhakaValidator = SessionValidator(
      TzZoneRules(tz.getLocation('Asia/Dhaka')),
    );
  });

  group('validateSegments', () {
    test('valid single closed segment returns null', () {
      expect(
        utcValidator.validateSegments(<Segment>[
          seg('s1', at(8, 0), at(9, 0)),
        ], at(10, 0)),
        isNull,
      );
    });

    test('endAt == startAt -> E_END_BEFORE_START (strict after)', () {
      final ValidationError? e = utcValidator.validateSegments(<Segment>[
        seg('s1', at(8, 0), at(8, 0)),
      ], at(10, 0));
      expect(e, isNotNull);
      expect(e!.code, ValidationCode.eEndBeforeStart);
      expect(e.message, 'End time must be after start time.');
    });

    test('endAt < startAt -> E_END_BEFORE_START', () {
      expect(
        utcValidator.validateSegments(<Segment>[
          seg('s1', at(9, 0), at(8, 0)),
        ], at(10, 0))!.code,
        ValidationCode.eEndBeforeStart,
      );
    });

    test('overlapping segments -> E_SEGMENT_ORDER', () {
      // [8:00-9:00], [8:30-9:30]: second starts before first ends.
      final ValidationError? e = utcValidator.validateSegments(<Segment>[
        seg('s1', at(8, 0), at(9, 0)),
        seg('s2', at(8, 30), at(9, 30)),
      ], at(10, 0));
      expect(e, isNotNull);
      expect(e!.code, ValidationCode.eSegmentOrder);
      expect(
        e.message,
        'Segments must be in order and must not overlap, '
        'and only the last one can be open.',
      );
    });

    test('touching segments are allowed', () {
      expect(
        utcValidator.validateSegments(<Segment>[
          seg('s1', at(8, 0), at(9, 0)),
          seg('s2', at(9, 0), at(10, 0)),
        ], at(11, 0)),
        isNull,
      );
    });

    test('open segment that is not last -> E_SEGMENT_ORDER', () {
      expect(
        utcValidator.validateSegments(<Segment>[
          seg('s1', at(8, 0), null),
          seg('s2', at(9, 0), at(10, 0)),
        ], at(11, 0))!.code,
        ValidationCode.eSegmentOrder,
      );
    });

    test(
      'allowOpenLast: false with an open last segment -> E_SEGMENT_ORDER',
      () {
        expect(
          utcValidator
              .validateSegments(
                <Segment>[seg('s1', at(8, 0), null)],
                at(9, 0),
                allowOpenLast: false,
              )!
              .code,
          ValidationCode.eSegmentOrder,
        );
      },
    );

    test('time exactly now is valid; now + 1 is E_FUTURE', () {
      expect(
        utcValidator.validateSegments(<Segment>[
          seg('s1', at(8, 0), at(9, 0)),
        ], at(9, 0)),
        isNull,
      );
      final ValidationError? e = utcValidator.validateSegments(<Segment>[
        seg('s1', at(8, 0), at(9, 0, 1)),
      ], at(9, 0));
      expect(e, isNotNull);
      expect(e!.code, ValidationCode.eFuture);
      expect(e.message, 'Time cannot be in the future.');
    });

    test('start in the future -> E_FUTURE', () {
      expect(
        utcValidator.validateSegments(<Segment>[
          seg('s1', at(10, 1), null),
        ], at(10, 0))!.code,
        ValidationCode.eFuture,
      );
    });
  });

  group('validateNoOverlap (I6)', () {
    final List<Session> others = <Session>[
      otherSession(id: 'other', startedAt: at(8, 0), endedAt: at(9, 0)),
    ];

    test(
      'candidate 8:30-9:30 overlaps -> E_OVERLAP with conflictingSession',
      () {
        final ValidationError? e = utcValidator.validateNoOverlap(
          segments: <Segment>[seg('c1', at(8, 30), at(9, 30))],
          others: others,
          nowMs: at(10, 0),
        );
        expect(e, isNotNull);
        expect(e!.code, ValidationCode.eOverlap);
        expect(e.conflictingSession!.id, 'other');
      },
    );

    test('candidate 9:00-10:00 touches and is valid', () {
      expect(
        utcValidator.validateNoOverlap(
          segments: <Segment>[seg('c1', at(9, 0), at(10, 0))],
          others: others,
          nowMs: at(10, 0),
        ),
        isNull,
      );
    });

    test('candidate inside another session pause -> E_OVERLAP', () {
      // Other: 8:00-8:40 + 9:00-10:00 (pause 8:40-9:00). Pauses still occupy.
      final List<Session> paused = <Session>[
        otherSession(
          id: 'other',
          startedAt: at(8, 0),
          endedAt: at(10, 0),
          segments: <Segment>[
            seg('o1', at(8, 0), at(8, 40)),
            seg('o2', at(9, 0), at(10, 0)),
          ],
        ),
      ];
      expect(
        utcValidator
            .validateNoOverlap(
              segments: <Segment>[seg('c1', at(8, 45), at(8, 55))],
              others: paused,
              nowMs: at(11, 0),
            )!
            .code,
        ValidationCode.eOverlap,
      );
    });

    test('active other occupies [startedAt, now]', () {
      // Other started 8:00, still running, now 9:00.
      final List<Session> active = <Session>[
        otherSession(id: 'active', startedAt: at(8, 0), endedAt: null),
      ];
      expect(
        utcValidator
            .validateNoOverlap(
              segments: <Segment>[seg('c1', at(8, 30), at(8, 45))],
              others: active,
              nowMs: at(9, 0),
            )!
            .code,
        ValidationCode.eOverlap,
      );
      // Touching the running end (8:45-9:00... must not overlap: 9:00 == now).
      expect(
        utcValidator.validateNoOverlap(
          segments: <Segment>[seg('c1', at(9, 0), at(9, 30))],
          others: active,
          nowMs: at(9, 0),
        ),
        isNull,
        reason: 'candidate start == other end (now) touches, no overlap',
      );
    });

    test('excludeSessionId removes self-conflict', () {
      final List<Session> self = <Session>[
        otherSession(id: 'self', startedAt: at(8, 0), endedAt: at(9, 0)),
      ];
      expect(
        utcValidator.validateNoOverlap(
          segments: <Segment>[seg('c1', at(8, 30), at(9, 30))],
          others: self,
          nowMs: at(10, 0),
          excludeSessionId: 'self',
        ),
        isNull,
      );
    });

    test('earliest conflicting session is reported', () {
      final List<Session> many = <Session>[
        otherSession(id: 'later', startedAt: at(11, 0), endedAt: at(12, 0)),
        otherSession(id: 'earlier', startedAt: at(7, 0), endedAt: at(8, 0)),
      ];
      final ValidationError? e = utcValidator.validateNoOverlap(
        segments: <Segment>[seg('c1', at(7, 30), at(11, 30))],
        others: many,
        nowMs: at(13, 0),
      );
      expect(e!.conflictingSession!.id, 'earlier');
    });
  });

  group('validateSession (fixed check order)', () {
    test('empty list -> E_NO_TIME with exact message', () {
      final ValidationError? e = utcValidator.validateSession(
        segments: <Segment>[],
        others: <Session>[],
        nowMs: at(10, 0),
      );
      expect(e, isNotNull);
      expect(e!.code, ValidationCode.eNoTime);
      expect(e.message, 'The session must keep some studied time.');
    });

    test('zero total duration -> E_NO_TIME', () {
      expect(
        utcValidator
            .validateSession(
              segments: <Segment>[seg('s1', at(8, 0), at(8, 0))],
              others: <Session>[],
              nowMs: at(10, 0),
            )!
            .code,
        ValidationCode.eNoTime,
      );
    });

    test('valid composite session returns null', () {
      expect(
        utcValidator.validateSession(
          segments: <Segment>[
            seg('s1', at(8, 0), at(8, 40)),
            seg('s2', at(9, 0), at(9, 30)),
          ],
          others: <Session>[],
          nowMs: at(10, 0),
        ),
        isNull,
      );
    });

    test('E_END_BEFORE_START is checked before E_FUTURE', () {
      // Two segments: first valid (+60 min), second inverted (endAt <= startAt).
      // Total duration is positive so E_NO_TIME does not fire.
      // E_END_BEFORE_START is detected on the second segment before E_FUTURE.
      expect(
        utcValidator
            .validateSession(
              segments: <Segment>[
                seg('s1', at(8, 0), at(9, 0)), // +60 min
                seg('s2', at(9, 30), at(9, 0)), // 0 min; endAt <= startAt
              ],
              others: <Session>[],
              nowMs: at(9, 45),
            )!
            .code,
        ValidationCode.eEndBeforeStart,
      );
    });

    test('E_SEGMENT_ORDER is checked before E_FUTURE', () {
      // Overlapping segments whose ends are also in the future.
      expect(
        utcValidator
            .validateSession(
              segments: <Segment>[
                seg('s1', at(8, 0), at(9, 30)),
                seg('s2', at(9, 15), at(10, 30)),
              ],
              others: <Session>[],
              nowMs: at(9, 0),
            )!
            .code,
        ValidationCode.eSegmentOrder,
      );
    });

    test('running candidate (open last) validates and overlaps via now', () {
      final List<Session> others = <Session>[
        otherSession(id: 'other', startedAt: at(8, 0), endedAt: at(9, 0)),
      ];
      // Candidate 8:30-open, now 8:50, occupies [8:30, 8:50), overlaps other [8:00, 9:00).
      expect(
        utcValidator
            .validateSession(
              segments: <Segment>[seg('s1', at(8, 30), null)],
              others: others,
              nowMs: at(8, 50),
            )!
            .code,
        ValidationCode.eOverlap,
      );
    });
  });

  group('validateName', () {
    test('empty and blank -> E_NAME_EMPTY with exact message', () {
      final ValidationError? e = SessionValidator.validateName('   ');
      expect(e, isNotNull);
      expect(e!.code, ValidationCode.eNameEmpty);
      expect(e.message, 'Enter a name of 1 to 40 characters.');
    });

    test('41 chars -> E_NAME_EMPTY; 40 chars valid', () {
      expect(
        SessionValidator.validateName('a' * 41)!.code,
        ValidationCode.eNameEmpty,
      );
      expect(SessionValidator.validateName('a' * 40), isNull);
    });

    test('trimmed name accepted', () {
      expect(SessionValidator.validateName(' BCS '), isNull);
    });
  });

  group('E_OVERLAP message in Dhaka zone', () {
    test('renders Tue 10 Nov, 8:00 AM-9:10 AM', () {
      // Other: 02:00Z-03:10Z = 08:00-09:10 local Dhaka (UTC+6).
      final ValidationError? e = dhakaValidator.validateNoOverlap(
        segments: <Segment>[seg('c1', at(2, 30), at(3, 30))],
        others: <Session>[
          otherSession(id: 'other', startedAt: at(2, 0), endedAt: at(3, 10)),
        ],
        nowMs: at(4, 0),
      );
      expect(e, isNotNull);
      expect(
        e!.message,
        'This overlaps your session on Tue 10 Nov, 8:00 AM-9:10 AM.',
      );
    });
  });

  group('message templates match spec §15 and T-20 additions', () {
    test('templates are exactly the §15 table', () {
      expect(
        ValidationCode.eEndBeforeStart.template,
        'End time must be after start time.',
      );
      expect(ValidationCode.eFuture.template, 'Time cannot be in the future.');
      expect(
        ValidationCode.eOverlap.template,
        'This overlaps your session on {date}, {start}-{end}.',
      );
      expect(
        ValidationCode.eNoTime.template,
        'The session must keep some studied time.',
      );
      expect(
        ValidationCode.eActiveExists.template,
        'Finish or discard your current session first.',
      );
      expect(
        ValidationCode.eNameEmpty.template,
        'Enter a name of 1 to 40 characters.',
      );
      expect(ValidationCode.eNameTaken.template, 'This name already exists.');
      expect(
        ValidationCode.eHasSessions.template,
        'This has study logs. Archive it instead.',
      );
      expect(
        ValidationCode.eSegmentOrder.template,
        'Segments must be in order and must not overlap, '
        'and only the last one can be open.',
      );
      expect(
        ValidationCode.eNoteTooLong.template,
        'Note must be 280 characters or fewer.',
      );
      expect(
        ValidationCode.eSessionNotCompleted.template,
        'Finish this session before editing it.',
      );
      expect(
        ValidationCode.eSubjectPlanMismatch.template,
        'This subject does not belong to the selected plan.',
      );
      expect(
        ValidationCode.eSubjectArchived.template,
        'This subject is archived. Unarchive it first.',
      );
      expect(ValidationCode.eNotFound.template, 'This item no longer exists.');
    });

    test('spec identifiers are the uppercase table keys', () {
      final Map<String, String> expected = <String, String>{
        'eEndBeforeStart': 'E_END_BEFORE_START',
        'eFuture': 'E_FUTURE',
        'eOverlap': 'E_OVERLAP',
        'eNoTime': 'E_NO_TIME',
        'eActiveExists': 'E_ACTIVE_EXISTS',
        'eNameEmpty': 'E_NAME_EMPTY',
        'eNameTaken': 'E_NAME_TAKEN',
        'eHasSessions': 'E_HAS_SESSIONS',
        'eSegmentOrder': 'E_SEGMENT_ORDER',
        'eDefaultPlan': 'E_DEFAULT_PLAN',
        'ePlanArchived': 'E_PLAN_ARCHIVED',
        'eSubjectArchived': 'E_SUBJECT_ARCHIVED',
        'eNotFound': 'E_NOT_FOUND',
        'eNoteTooLong': 'E_NOTE_TOO_LONG',
        'eSessionNotCompleted': 'E_SESSION_NOT_COMPLETED',
        'eSubjectPlanMismatch': 'E_SUBJECT_PLAN_MISMATCH',
        'eSessionNotActive': 'E_SESSION_NOT_ACTIVE',
      };
      for (final ValidationCode code in ValidationCode.values) {
        expect(
          code.code,
          expected[code.name],
          reason: '${code.name} identifier mismatch',
        );
      }
    });
  });

  group('T-20 edit error codes', () {
    test('note too long message is exact', () {
      expect(
        ValidationCode.eNoteTooLong.template,
        'Note must be 280 characters or fewer.',
      );
    });

    test('session not completed message is exact', () {
      expect(
        ValidationCode.eSessionNotCompleted.template,
        'Finish this session before editing it.',
      );
    });

    test('subject-plan mismatch message is exact', () {
      expect(
        ValidationCode.eSubjectPlanMismatch.template,
        'This subject does not belong to the selected plan.',
      );
    });

    test('session not active message is exact (T-25)', () {
      expect(
        ValidationCode.eSessionNotActive.template,
        'This session is already finished.',
      );
      expect(
        ValidationCode.fromStored('E_SESSION_NOT_ACTIVE'),
        ValidationCode.eSessionNotActive,
      );
    });

    test('the reused codes keep their existing messages', () {
      expect(ValidationCode.eNotFound.template, 'This item no longer exists.');
      expect(
        ValidationCode.eSegmentOrder.template,
        'Segments must be in order and must not overlap, '
        'and only the last one can be open.',
      );
    });

    test('fromStored round-trips the new codes', () {
      expect(
        ValidationCode.fromStored('E_NOTE_TOO_LONG'),
        ValidationCode.eNoteTooLong,
      );
      expect(
        ValidationCode.fromStored('E_SESSION_NOT_COMPLETED'),
        ValidationCode.eSessionNotCompleted,
      );
      expect(
        ValidationCode.fromStored('E_SUBJECT_PLAN_MISMATCH'),
        ValidationCode.eSubjectPlanMismatch,
      );
    });
  });
}
