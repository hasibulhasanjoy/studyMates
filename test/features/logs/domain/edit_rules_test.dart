@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/study_day.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/features/logs/domain/edit_models.dart';
import 'package:studymates/features/logs/domain/edit_rules.dart';
import 'package:studymates/features/logs/domain/manual_session_draft.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';

import '../../../support/tz_zone_rules.dart';

/// UTC epoch ms on Wednesday 2026-11-11 (the study-day test uses its boundary).
int at(int day, int hour, int minute) =>
    DateTime.utc(2026, 11, day, hour, minute).millisecondsSinceEpoch;

/// UTC epoch ms on the fixed test day, Wednesday 2026-11-11.
int ms(int hour, int minute) => at(11, hour, minute);

final int nowMs = ms(12, 0);

EditedSegment seg(
  int startHour,
  int startMinute,
  int endHour,
  int endMinute, {
  String? id,
}) {
  return EditedSegment(
    id: id,
    startAt: ms(startHour, startMinute),
    endAt: ms(endHour, endMinute),
  );
}

/// The dry run A/B starting list: [8:00-8:40], [9:10-10:00] (90 min).
List<EditedSegment> dryRunSegments() => <EditedSegment>[
  seg(8, 0, 8, 40, id: 'seg-1'),
  seg(9, 10, 10, 0, id: 'seg-2'),
];

EditValidationResult run(
  List<EditedSegment> segments, {
  List<OccupiedRange> others = const <OccupiedRange>[],
  String? note,
}) {
  return EditRules.validate(
    segments: segments,
    nowMs: nowMs,
    otherSessions: others,
    note: note,
  );
}

EditValid validOf(EditValidationResult result) {
  expect(result, isA<EditValid>());
  return result as EditValid;
}

ValidationCode codeOf(EditValidationResult result) {
  expect(result, isA<EditInvalid>());
  return (result as EditInvalid).code;
}

void main() {
  late ZoneRules zone;

  setUpAll(() {
    tzdata.initializeTimeZones();
    zone = TzZoneRules(tz.UTC);
  });

  group('valid edits', () {
    test('one segment derives start, end and duration', () {
      final EditValid valid = validOf(
        run(<EditedSegment>[seg(8, 0, 8, 40, id: 'seg-1')]),
      );
      expect(valid.startedAt, ms(8, 0));
      expect(valid.endedAt, ms(8, 40));
      expect(valid.durationMs, const Duration(minutes: 40).inMilliseconds);
      expect(valid.segments, hasLength(1));
      expect(valid.note, isNull);
    });

    test('three segments keep their order and sum their lengths', () {
      final List<EditedSegment> segments = <EditedSegment>[
        seg(8, 0, 8, 40),
        seg(9, 0, 9, 30),
        seg(10, 0, 10, 20),
      ];
      final EditValid valid = validOf(run(segments));
      expect(valid.segments, equals(segments));
      expect(valid.startedAt, ms(8, 0));
      expect(valid.endedAt, ms(10, 20));
      expect(valid.durationMs, const Duration(minutes: 90).inMilliseconds);
    });

    test('touching segments are valid', () {
      validOf(
        run(<EditedSegment>[
          seg(8, 0, 9, 0),
          seg(9, 0, 10, 0),
        ]),
      );
    });

    test('a time exactly equal to now is valid', () {
      final EditValid valid = validOf(
        run(<EditedSegment>[seg(11, 0, 12, 0)]),
      );
      expect(valid.endedAt, nowMs);
    });
  });

  group('dry runs A and B (functional spec §10)', () {
    test('dry run A: extending the last end gives 120 min', () {
      final EditValid valid = validOf(
        run(<EditedSegment>[
          seg(8, 0, 8, 40, id: 'seg-1'),
          seg(9, 10, 10, 30, id: 'seg-2'),
        ]),
      );
      expect(valid.startedAt, ms(8, 0));
      expect(valid.endedAt, ms(10, 30));
      expect(valid.durationMs, const Duration(minutes: 120).inMilliseconds);
    });

    test('dry run B: removing the second segment and trimming gives 20 min',
        () {
      final EditValid valid = validOf(
        run(<EditedSegment>[seg(8, 0, 8, 20, id: 'seg-1')]),
      );
      expect(valid.startedAt, ms(8, 0));
      expect(valid.endedAt, ms(8, 20));
      expect(valid.durationMs, const Duration(minutes: 20).inMilliseconds);
    });
  });

  group('mergeAdjacent (FR-EDT-11)', () {
    test('merging the pair turns the pause into studied time', () {
      final List<EditedSegment> merged = EditRules.mergeAdjacent(
        dryRunSegments(),
        0,
      );
      expect(merged, hasLength(1));
      expect(merged.single.id, 'seg-1');
      expect(merged.single.startAt, ms(8, 0));
      expect(merged.single.endAt, ms(10, 0));
      final EditValid valid = validOf(run(merged));
      expect(valid.durationMs, const Duration(minutes: 120).inMilliseconds);
    });

    test('a middle merge in a three-segment session keeps the first id', () {
      final List<EditedSegment> merged = EditRules.mergeAdjacent(
        <EditedSegment>[
          seg(8, 0, 8, 30, id: 'a'),
          seg(9, 0, 9, 30, id: 'b'),
          seg(10, 0, 10, 30, id: 'c'),
        ],
        1,
      );
      expect(merged.map((EditedSegment s) => s.id).toList(), <String>['a', 'b']);
      expect(merged[1].startAt, ms(9, 0));
      expect(merged[1].endAt, ms(10, 30));
    });

    test('fewer than two segments throws ArgumentError', () {
      expect(
        () => EditRules.mergeAdjacent(<EditedSegment>[], 0),
        throwsArgumentError,
      );
      expect(
        () => EditRules.mergeAdjacent(<EditedSegment>[seg(8, 0, 9, 0)], 0),
        throwsArgumentError,
      );
    });

    test('an out-of-range index throws ArgumentError', () {
      expect(() => EditRules.mergeAdjacent(dryRunSegments(), -1), throwsArgumentError);
      expect(() => EditRules.mergeAdjacent(dryRunSegments(), 1), throwsArgumentError);
      expect(() => EditRules.mergeAdjacent(dryRunSegments(), 99), throwsArgumentError);
    });

    test('the input list is not mutated', () {
      final List<EditedSegment> input = dryRunSegments();
      final List<EditedSegment> before = List<EditedSegment>.of(input);
      EditRules.mergeAdjacent(input, 0);
      expect(input, equals(before));
      expect(input, hasLength(2));
    });
  });

  group('E_NO_TIME', () {
    test('an empty list is rejected', () {
      expect(codeOf(run(<EditedSegment>[])), ValidationCode.eNoTime);
    });
  });

  group('E_END_BEFORE_START', () {
    test('end before start is rejected', () {
      expect(codeOf(run(<EditedSegment>[seg(9, 0, 8, 0)])), ValidationCode.eEndBeforeStart);
    });

    test('end equal to start is rejected', () {
      expect(codeOf(run(<EditedSegment>[seg(8, 0, 8, 0)])), ValidationCode.eEndBeforeStart);
    });
  });

  group('E_FUTURE', () {
    test('an end after now is rejected', () {
      expect(codeOf(run(<EditedSegment>[seg(11, 0, 12, 1)])), ValidationCode.eFuture);
    });

    test('a start after now is rejected', () {
      expect(codeOf(run(<EditedSegment>[seg(12, 30, 13, 0)])), ValidationCode.eFuture);
    });

    test('an end equal to now is accepted', () {
      validOf(run(<EditedSegment>[seg(11, 0, 12, 0)]));
    });
  });

  group('E_SEGMENT_ORDER', () {
    test('overlapping segments are rejected', () {
      expect(
        codeOf(
          run(<EditedSegment>[
            seg(8, 0, 9, 0),
            seg(8, 30, 9, 30),
          ]),
        ),
        ValidationCode.eSegmentOrder,
      );
    });

    test('out-of-order segments are rejected', () {
      expect(
        codeOf(
          run(<EditedSegment>[
            seg(9, 0, 10, 0),
            seg(8, 0, 8, 30),
          ]),
        ),
        ValidationCode.eSegmentOrder,
      );
    });

    test('touching segments are valid', () {
      validOf(
        run(<EditedSegment>[
          seg(8, 0, 8, 40),
          seg(8, 40, 9, 0),
        ]),
      );
    });
  });

  group('E_OVERLAP (I6, D3, D4)', () {
    String? conflictId(EditValidationResult result) {
      expect(result, isA<EditInvalid>());
      return (result as EditInvalid).conflict?.sessionId;
    }

    test('overlap on the start side is rejected', () {
      final EditValidationResult result = run(
        <EditedSegment>[seg(8, 0, 9, 0)],
        others: <OccupiedRange>[
          OccupiedRange(sessionId: 'other', startedAt: ms(7, 0), endedAt: ms(8, 30)),
        ],
      );
      expect(codeOf(result), ValidationCode.eOverlap);
      expect(conflictId(result), 'other');
    });

    test('overlap on the end side is rejected', () {
      final EditValidationResult result = run(
        <EditedSegment>[seg(8, 0, 9, 40)],
        others: <OccupiedRange>[
          OccupiedRange(sessionId: 'other', startedAt: ms(9, 30), endedAt: ms(10, 30)),
        ],
      );
      expect(codeOf(result), ValidationCode.eOverlap);
    });

    test('an other session fully containing the edit is rejected', () {
      final EditValidationResult result = run(
        <EditedSegment>[seg(8, 0, 9, 0)],
        others: <OccupiedRange>[
          OccupiedRange(sessionId: 'other', startedAt: ms(7, 0), endedAt: ms(11, 0)),
        ],
      );
      expect(codeOf(result), ValidationCode.eOverlap);
    });

    test('an other session fully contained in the edit is rejected', () {
      final EditValidationResult result = run(
        <EditedSegment>[seg(8, 0, 9, 0)],
        others: <OccupiedRange>[
          OccupiedRange(sessionId: 'other', startedAt: ms(8, 10), endedAt: ms(8, 20)),
        ],
      );
      expect(codeOf(result), ValidationCode.eOverlap);
    });

    test('a session inside a pause gap still conflicts (D4)', () {
      final EditValidationResult result = run(
        dryRunSegments(),
        others: <OccupiedRange>[
          OccupiedRange(sessionId: 'other', startedAt: ms(8, 45), endedAt: ms(9, 0)),
        ],
      );
      expect(codeOf(result), ValidationCode.eOverlap);
      expect(conflictId(result), 'other');
    });

    test('touching another session on either side is valid', () {
      validOf(
        run(
          <EditedSegment>[seg(8, 0, 10, 0)],
          others: <OccupiedRange>[
            OccupiedRange(sessionId: 'before', startedAt: ms(7, 0), endedAt: ms(8, 0)),
            OccupiedRange(sessionId: 'after', startedAt: ms(10, 0), endedAt: ms(11, 0)),
          ],
        ),
      );
    });

    test('an active session uses now as its end (D5)', () {
      final EditValidationResult result = run(
        <EditedSegment>[seg(11, 0, 11, 30)],
        others: const <OccupiedRange>[
          OccupiedRange(sessionId: 'active', startedAt: 0),
        ],
      );
      expect(codeOf(result), ValidationCode.eOverlap);
      expect(conflictId(result), 'active');
    });

    test('an active session starting at the edit end touches and is valid', () {
      validOf(
        run(
          <EditedSegment>[seg(10, 0, 11, 0)],
          others: <OccupiedRange>[
            OccupiedRange(sessionId: 'active', startedAt: ms(11, 0)),
          ],
        ),
      );
    });

    test('the earliest conflicting range is reported', () {
      final EditValidationResult result = run(
        <EditedSegment>[seg(8, 0, 10, 0)],
        others: <OccupiedRange>[
          OccupiedRange(sessionId: 'later', startedAt: ms(9, 0), endedAt: ms(9, 30)),
          OccupiedRange(sessionId: 'earlier', startedAt: ms(7, 0), endedAt: ms(8, 30)),
        ],
      );
      expect(codeOf(result), ValidationCode.eOverlap);
      expect(conflictId(result), 'earlier');
    });
  });

  group('note (D12)', () {
    test('null stays null', () {
      expect(validOf(run(<EditedSegment>[seg(8, 0, 9, 0)])).note, isNull);
    });

    test('blank becomes null', () {
      expect(
        validOf(run(<EditedSegment>[seg(8, 0, 9, 0)], note: '   ')).note,
        isNull,
      );
    });

    test('a note is trimmed', () {
      expect(
        validOf(run(<EditedSegment>[seg(8, 0, 9, 0)], note: '  BCS  ')).note,
        'BCS',
      );
    });

    test('exactly 280 runes is valid', () {
      final String note = 'a' * 280;
      expect(validOf(run(<EditedSegment>[seg(8, 0, 9, 0)], note: note)).note, note);
    });

    test('281 runes is E_NOTE_TOO_LONG', () {
      expect(
        codeOf(run(<EditedSegment>[seg(8, 0, 9, 0)], note: 'a' * 281)),
        ValidationCode.eNoteTooLong,
      );
    });

    test('280 Bangla characters are valid', () {
      final String note = '\u0995' * 280;
      expect(validOf(run(<EditedSegment>[seg(8, 0, 9, 0)], note: note)).note, note);
    });

    test('emoji are counted by rune, not UTF-16 unit', () {
      final String note = '\u{1F600}' * 280;
      expect(note.length, 560);
      expect(validOf(run(<EditedSegment>[seg(8, 0, 9, 0)], note: note)).note, note);
      expect(
        codeOf(run(<EditedSegment>[seg(8, 0, 9, 0)], note: '\u{1F600}' * 281)),
        ValidationCode.eNoteTooLong,
      );
    });
  });

  group('precedence (D8)', () {
    test('no time beats every other failure', () {
      expect(
        codeOf(
          run(
            <EditedSegment>[],
            note: 'a' * 281,
            others: <OccupiedRange>[
              OccupiedRange(sessionId: 'other', startedAt: ms(0, 0), endedAt: ms(23, 0)),
            ],
          ),
        ),
        ValidationCode.eNoTime,
      );
    });

    test('end before start beats future', () {
      expect(
        codeOf(run(<EditedSegment>[seg(13, 0, 12, 0)])),
        ValidationCode.eEndBeforeStart,
      );
    });

    test('future beats overlap', () {
      expect(
        codeOf(
          run(
            <EditedSegment>[seg(11, 0, 13, 0)],
            others: <OccupiedRange>[
              OccupiedRange(sessionId: 'other', startedAt: ms(11, 30), endedAt: ms(12, 0)),
            ],
          ),
        ),
        ValidationCode.eFuture,
      );
    });

    test('segment order beats session overlap', () {
      expect(
        codeOf(
          run(
            <EditedSegment>[
              seg(8, 0, 9, 30),
              seg(8, 30, 9, 0),
            ],
            others: <OccupiedRange>[
              OccupiedRange(sessionId: 'other', startedAt: ms(8, 0), endedAt: ms(9, 0)),
            ],
          ),
        ),
        ValidationCode.eSegmentOrder,
      );
    });

    test('overlap beats a too-long note', () {
      expect(
        codeOf(
          run(
            <EditedSegment>[seg(8, 0, 9, 0)],
            note: 'a' * 281,
            others: <OccupiedRange>[
              OccupiedRange(sessionId: 'other', startedAt: ms(7, 0), endedAt: ms(8, 30)),
            ],
          ),
        ),
        ValidationCode.eOverlap,
      );
    });
  });

  group('study-day attribution (functional spec §11)', () {
    test('moving the first start across the 04:00 boundary changes the day',
        () {
      const int dayStart = 4 * 60;
      final EditValid lateStart = validOf(
        run(<EditedSegment>[
          EditedSegment(
            id: 'seg-1',
            startAt: at(11, 5, 0),
            endAt: at(11, 6, 0),
          ),
        ]),
      );
      final EditValid earlyStart = validOf(
        run(<EditedSegment>[
          EditedSegment(
            id: 'seg-1',
            startAt: at(11, 3, 0),
            endAt: at(11, 4, 0),
          ),
        ]),
      );

      expect(
        StudyDay.studyDayOf(earlyStart.startedAt, dayStart, zone),
        const DateOnly(2026, 11, 10),
      );
      expect(
        StudyDay.studyDayOf(lateStart.startedAt, dayStart, zone),
        const DateOnly(2026, 11, 11),
      );
    });
  });

  group('manual session (T-22)', () {
    // Test table of ticket T-22 section 5, File 2: now is 11:00 PM.
    int now() => ms(23, 0);

    ManualSessionDraft draft(
      int startHour,
      int startMinute,
      int endHour,
      int endMinute, {
      String? note,
    }) {
      return ManualSessionDraft(
        planId: 'p1',
        startMs: ms(startHour, startMinute),
        endMs: ms(endHour, endMinute),
        note: note,
      );
    }

    EditValidationResult runManual(
      ManualSessionDraft value, {
      List<OccupiedRange> others = const <OccupiedRange>[],
      int? nowOverride,
    }) {
      return EditRules.validateManualSession(
        draft: value,
        nowMs: nowOverride ?? now(),
        otherSessions: others,
      );
    }

    test('1. 8:00 PM to 9:30 PM gives one 90 minute segment', () {
      final EditValid valid = validOf(runManual(draft(20, 0, 21, 30)));

      expect(valid.segments, hasLength(1));
      expect(valid.startedAt, ms(20, 0));
      expect(valid.endedAt, ms(21, 30));
      expect(valid.durationMs, const Duration(minutes: 90).inMilliseconds);
    });

    test('2. equal start and end is E_END_BEFORE_START', () {
      expect(
        codeOf(runManual(draft(21, 0, 21, 0))),
        ValidationCode.eEndBeforeStart,
      );
    });

    test('3. end before start is E_END_BEFORE_START', () {
      expect(
        codeOf(runManual(draft(22, 0, 21, 0))),
        ValidationCode.eEndBeforeStart,
      );
    });

    test('4. an end one minute after now is E_FUTURE', () {
      expect(
        codeOf(runManual(draft(22, 30, 23, 1))),
        ValidationCode.eFuture,
      );
    });

    test('5. a start in the future is E_FUTURE', () {
      expect(
        codeOf(runManual(draft(23, 10, 23, 30))),
        ValidationCode.eFuture,
      );
    });

    test('6. overlap with a completed session carries that session', () {
      final EditInvalid invalid = runManual(
        draft(21, 30, 22, 30),
        others: <OccupiedRange>[
          OccupiedRange(
            sessionId: 'other',
            startedAt: ms(21, 0),
            endedAt: ms(22, 0),
          ),
        ],
      ) as EditInvalid;

      expect(invalid.code, ValidationCode.eOverlap);
      expect(invalid.conflict!.sessionId, 'other');
      expect(invalid.conflict!.startedAt, ms(21, 0));
      expect(invalid.conflict!.endedAt, ms(22, 0));
    });

    test('7. touching ranges follow the existing validator rule', () {
      final List<OccupiedRange> others = <OccupiedRange>[
        OccupiedRange(
          sessionId: 'other',
          startedAt: ms(21, 0),
          endedAt: ms(22, 0),
        ),
      ];
      final ManualSessionDraft touching = draft(20, 0, 21, 0);

      final EditValidationResult manual = runManual(touching, others: others);
      final EditValidationResult edited = EditRules.validate(
        segments: <EditedSegment>[
          EditedSegment(startAt: touching.startMs, endAt: touching.endMs),
        ],
        nowMs: now(),
        otherSessions: others,
      );

      expect(manual, isA<EditValid>());
      expect(edited, isA<EditValid>());
    });

    test('8. overlap with an active session uses [startedAt, now]', () {
      final EditInvalid invalid = runManual(
        draft(18, 0, 20, 0),
        others: <OccupiedRange>[
          OccupiedRange(sessionId: 'active', startedAt: ms(19, 0)),
        ],
      ) as EditInvalid;

      expect(invalid.code, ValidationCode.eOverlap);
      expect(invalid.conflict!.sessionId, 'active');
      expect(invalid.conflict!.endedAt, isNull);
    });

    test('9. a manual session ending before the active start is valid', () {
      validOf(
        runManual(
          draft(17, 0, 18, 30),
          others: <OccupiedRange>[
            OccupiedRange(sessionId: 'active', startedAt: ms(19, 0)),
          ],
        ),
      );
    });

    test('10. fully inside a long existing session is E_OVERLAP', () {
      expect(
        codeOf(
          runManual(
            draft(21, 15, 21, 45),
            others: <OccupiedRange>[
              OccupiedRange(
                sessionId: 'long',
                startedAt: ms(20, 0),
                endedAt: ms(22, 0),
              ),
            ],
          ),
        ),
        ValidationCode.eOverlap,
      );
    });

    test('11. fully containing an existing session is E_OVERLAP', () {
      expect(
        codeOf(
          runManual(
            draft(20, 0, 22, 0),
            others: <OccupiedRange>[
              OccupiedRange(
                sessionId: 'inside',
                startedAt: ms(20, 30),
                endedAt: ms(21, 0),
              ),
            ],
          ),
        ),
        ValidationCode.eOverlap,
      );
    });

    test('normalizes the draft before validating (A10)', () {
      final EditValid valid = validOf(
        runManual(
          ManualSessionDraft(
            planId: 'p1',
            startMs: at(11, 20, 0) + 42 * 1000 + 999,
            endMs: at(11, 21, 30) + 59 * 1000,
          ),
        ),
      );

      expect(valid.startedAt, ms(20, 0));
      expect(valid.endedAt, ms(21, 30));
    });
  });

  group('purity', () {
    test('validate never mutates its inputs', () {
      final List<EditedSegment> segments = dryRunSegments();
      final List<EditedSegment> before = List<EditedSegment>.of(segments);
      final List<OccupiedRange> others = <OccupiedRange>[
        OccupiedRange(sessionId: 'other', startedAt: ms(7, 0), endedAt: ms(8, 30)),
      ];
      final List<OccupiedRange> othersBefore = List<OccupiedRange>.of(others);

      run(segments, others: others, note: '  note  ');

      expect(segments, equals(before));
      expect(others, equals(othersBefore));
    });
  });
}
