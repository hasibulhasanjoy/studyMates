@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/dashboard/domain/day_timeline_layout.dart';
import 'package:studymates/features/timer/domain/segment.dart';

int at(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 11, day, hour, minute).millisecondsSinceEpoch;

const int _hour = Duration.millisecondsPerHour;

void main() {
  group('DayTimelineLayout', () {
    test('positions one block per segment by real milliseconds', () {
      final DayTimeline timeline = DayTimelineLayout.build(
        sessions: <String, List<Segment>>{
          's1': <Segment>[
            Segment(id: 'g1', startAt: at(10, 8), endAt: at(10, 8, 40)),
            Segment(id: 'g2', startAt: at(10, 9, 10), endAt: at(10, 10)),
          ],
        },
        rangeStartMs: at(10, 0),
        rangeEndMs: at(11, 0),
      );

      expect(timeline.blocks, hasLength(2));
      final TimelineBlock first = timeline.blocks[0];
      expect(first.sessionId, 's1');
      expect(first.segmentId, 'g1');
      expect(first.startMs, at(10, 8));
      expect(first.endMs, at(10, 8, 40));
      expect(first.startFraction, closeTo(480 / 1440, 1e-9));
      expect(first.endFraction, closeTo(520 / 1440, 1e-9));
      expect(first.widthFraction, closeTo(40 / 1440, 1e-9));
      expect(first.clippedAtEnd, isFalse);

      final TimelineBlock second = timeline.blocks[1];
      expect(second.startFraction, closeTo(550 / 1440, 1e-9));
      expect(second.endFraction, closeTo(600 / 1440, 1e-9));
      expect(timeline.continuesPastDayEnd, isFalse);

      expect(timeline.labelInstantsMs, <int>[
        at(10, 0),
        at(10, 6),
        at(10, 12),
        at(10, 18),
      ]);
    });

    test('starts the axis at the configured day start', () {
      final DayTimeline timeline = DayTimelineLayout.build(
        sessions: <String, List<Segment>>{
          's1': <Segment>[
            Segment(id: 'g1', startAt: at(10, 23), endAt: at(11, 1, 30)),
          ],
        },
        rangeStartMs: at(10, 4),
        rangeEndMs: at(11, 4),
      );

      expect(timeline.blocks, hasLength(1));
      final TimelineBlock block = timeline.blocks.single;
      expect(block.startFraction, closeTo(19 / 24, 1e-9));
      expect(block.endFraction, closeTo(21.5 / 24, 1e-9));
      expect(block.clippedAtEnd, isFalse);
      expect(timeline.labelInstantsMs, <int>[
        at(10, 4),
        at(10, 10),
        at(10, 16),
        at(10, 22),
      ]);
    });

    test('clips a segment past the day end and flags it', () {
      final DayTimeline timeline = DayTimelineLayout.build(
        sessions: <String, List<Segment>>{
          's1': <Segment>[
            Segment(id: 'g1', startAt: at(11, 3), endAt: at(11, 5)),
          ],
        },
        rangeStartMs: at(10, 4),
        rangeEndMs: at(11, 4),
      );

      final TimelineBlock block = timeline.blocks.single;
      expect(block.startFraction, closeTo(23 / 24, 1e-9));
      expect(block.endFraction, 1);
      expect(block.endMs, at(11, 4));
      expect(block.clippedAtEnd, isTrue);
      expect(timeline.continuesPastDayEnd, isTrue);
    });

    test('a segment ending exactly at the day end is not clipped', () {
      final DayTimeline timeline = DayTimelineLayout.build(
        sessions: <String, List<Segment>>{
          's1': <Segment>[
            Segment(id: 'g1', startAt: at(10, 23), endAt: at(11, 0)),
          ],
        },
        rangeStartMs: at(10, 0),
        rangeEndMs: at(11, 0),
      );

      expect(timeline.blocks.single.endFraction, 1);
      expect(timeline.blocks.single.clippedAtEnd, isFalse);
      expect(timeline.continuesPastDayEnd, isFalse);
    });

    test('drops open segments and segments wholly outside the day', () {
      final DayTimeline timeline = DayTimelineLayout.build(
        sessions: <String, List<Segment>>{
          'running': <Segment>[Segment(id: 'open', startAt: at(10, 9), endAt: null)],
          'future': <Segment>[
            Segment(id: 'later', startAt: at(11, 5), endAt: at(11, 6)),
          ],
          'past': <Segment>[
            Segment(id: 'earlier', startAt: at(9, 5), endAt: at(9, 6)),
          ],
        },
        rangeStartMs: at(10, 0),
        rangeEndMs: at(11, 0),
      );

      expect(timeline.isEmpty, isTrue);
      expect(timeline.continuesPastDayEnd, isFalse);
      expect(timeline.labelInstantsMs, hasLength(4));
    });

    test('sorts blocks chronologically across sessions', () {
      final DayTimeline timeline = DayTimelineLayout.build(
        sessions: <String, List<Segment>>{
          'late': <Segment>[
            Segment(id: 'b', startAt: at(10, 10), endAt: at(10, 11)),
          ],
          'early': <Segment>[
            Segment(id: 'a', startAt: at(10, 9), endAt: at(10, 9, 30)),
          ],
        },
        rangeStartMs: at(10, 0),
        rangeEndMs: at(11, 0),
      );

      expect(timeline.blocks.map((TimelineBlock b) => b.segmentId), <String>[
        'a',
        'b',
      ]);
    });

    test('23-hour and 25-hour days use their real length', () {
      final int start = at(10, 0);
      final DayTimeline shortDay = DayTimelineLayout.build(
        sessions: const <String, List<Segment>>{},
        rangeStartMs: start,
        rangeEndMs: start + 23 * _hour,
      );
      expect(shortDay.labelInstantsMs[1], start + 5 * _hour + 45 * 60 * 1000);
      expect(shortDay.labelInstantsMs[2], start + 11 * _hour + 30 * 60 * 1000);
      expect(shortDay.labelInstantsMs[3], start + 17 * _hour + 15 * 60 * 1000);

      final DayTimeline longDay = DayTimelineLayout.build(
        sessions: const <String, List<Segment>>{},
        rangeStartMs: start,
        rangeEndMs: start + 25 * _hour,
      );
      expect(longDay.labelInstantsMs[1], start + 6 * _hour + 15 * 60 * 1000);
      expect(longDay.labelInstantsMs[2], start + 12 * _hour + 30 * 60 * 1000);
      expect(longDay.labelInstantsMs[3], start + 18 * _hour + 45 * 60 * 1000);
    });

    test('rejects an empty or reversed range', () {
      expect(
        () => DayTimelineLayout.build(
          sessions: const <String, List<Segment>>{},
          rangeStartMs: at(10, 0),
          rangeEndMs: at(10, 0),
        ),
        throwsArgumentError,
      );
      expect(
        () => DayTimelineLayout.build(
          sessions: const <String, List<Segment>>{},
          rangeStartMs: at(11, 0),
          rangeEndMs: at(10, 0),
        ),
        throwsArgumentError,
      );
    });
  });
}
