@Timeout(Duration(seconds: 30))
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/settings/domain/log_export_builder.dart';
import 'package:studymates/features/settings/domain/log_export_item.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

const int minute = 60000;
const int hour = 60 * minute;

/// Fixed +6 offset: the calendar fields of the result are local wall time
/// (the app passes `ZoneRules.toWallClock`, which behaves the same way).
DateTime toLocal(int ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).add(
      const Duration(hours: 6),
    );

/// UTC instant whose +6 wall clock is [year]-[month]-[day] [hour]:[minute].
int at(int year, int month, int day, int hourOfDay, int minuteOfHour) =>
    DateTime.utc(year, month, day, hourOfDay - 6, minuteOfHour)
        .millisecondsSinceEpoch;

LogExportItem item({
  required String id,
  required String plan,
  String? subject,
  required List<(int, int?)> segments,
  SessionSource source = SessionSource.timer,
  String? note,
  SessionStatus status = SessionStatus.completed,
  int? startedAt,
  int? endedAt,
}) {
  final List<Segment> parsed = <Segment>[
    for (int i = 0; i < segments.length; i++)
      Segment(id: '$id-s$i', startAt: segments[i].$1, endAt: segments[i].$2),
  ];
  return LogExportItem(
    session: Session(
      id: id,
      planId: 'plan-$plan',
      subjectId: subject == null ? null : 'subject-$subject',
      startedAt: startedAt ?? segments.first.$1,
      endedAt: endedAt ?? segments.last.$2,
      status: status,
      source: source,
      note: note,
      needsReview: false,
      createdAt: 0,
      updatedAt: 0,
      segments: parsed,
    ),
    planName: plan,
    subjectName: subject,
  );
}

String build(List<LogExportItem> items, {int nowMs = 0}) =>
    LogExportBuilder.build(items, toLocal: toLocal, nowMs: nowMs);

/// Data rows only; a quoted note may contain LF but never CRLF, so splitting
/// on the record separator is safe.
List<String> dataRows(String csv) {
  final List<String> rows = csv.split('\r\n');
  rows.removeLast();
  return rows.sublist(1);
}

String rowId(String row) => row.substring(0, row.indexOf(','));

void main() {
  group('document shape', () {
    test('header is exactly the nine required columns', () {
      final String text = build(const <LogExportItem>[]);
      expect(
        text,
        'session_id,plan,subject,started_at,ended_at,duration_minutes,'
        'paused_minutes,note,source\r\n',
      );
      expect(text.split('\r\n').first.split(','), LogExportBuilder.exportHeader);
    });

    test('no items returns the header row only', () {
      expect(dataRows(build(const <LogExportItem>[])), isEmpty);
    });

    test('every row, including the last, ends with CRLF', () {
      final String text = build(<LogExportItem>[
        item(
          id: 's1',
          plan: 'BCS',
          segments: <(int, int?)>[(at(2026, 11, 10, 8, 0), at(2026, 11, 10, 8, 30))],
        ),
      ]);
      expect(text.endsWith('\r\n'), isTrue);
      expect(text.split('\r\n').last, isEmpty);
    });
  });

  group('rows', () {
    test('timer session with two pauses', () {
      final String text = build(<LogExportItem>[
        item(
          id: 's1',
          plan: 'BCS',
          subject: 'English',
          segments: <(int, int?)>[
            (at(2026, 11, 10, 8, 0), at(2026, 11, 10, 8, 40)),
            (at(2026, 11, 10, 9, 0), at(2026, 11, 10, 9, 30)),
            (at(2026, 11, 10, 9, 45), at(2026, 11, 10, 10, 15)),
          ],
        ),
      ]);

      expect(
        dataRows(text),
        <String>[
          's1,BCS,English,2026-11-10T08:00:00,2026-11-10T10:15:00,'
              '100.00,35.00,,TIMER',
        ],
      );
    });

    test('manual session without a subject and a tricky note', () {
      final String note = 'Read "Ch 3", then\nreview';
      final String text = build(<LogExportItem>[
        item(
          id: 's2',
          plan: 'BCS',
          note: note,
          source: SessionSource.manual,
          segments: <(int, int?)>[
            (at(2026, 11, 11, 8, 0), at(2026, 11, 11, 8, 30)),
          ],
        ),
      ]);

      expect(
        dataRows(text),
        <String>[
          's2,BCS,,2026-11-11T08:00:00,2026-11-11T08:30:00,30.00,0.00,'
              '"Read ""Ch 3"", then\nreview",MANUAL',
        ],
      );
    });

    test('Bangla plan and subject stay intact and unquoted', () {
      final String text = build(<LogExportItem>[
        item(
          id: 'bn',
          plan: 'গণিত',
          subject: 'ইংরেজি',
          note: 'অধ্যায় ৩',
          segments: <(int, int?)>[
            (at(2026, 11, 10, 8, 0), at(2026, 11, 10, 8, 10)),
          ],
        ),
      ]);

      expect(
        dataRows(text),
        <String>[
          'bn,গণিত,ইংরেজি,2026-11-10T08:00:00,2026-11-10T08:10:00,'
              '10.00,0.00,অধ্যায় ৩,TIMER',
        ],
      );
    });

    test('an edited session with a gap reports the pause', () {
      final String text = build(<LogExportItem>[
        item(
          id: 'gap',
          plan: 'BCS',
          source: SessionSource.manual,
          segments: <(int, int?)>[
            (at(2026, 11, 10, 8, 0), at(2026, 11, 10, 8, 20)),
            (at(2026, 11, 10, 8, 50), at(2026, 11, 10, 9, 10)),
          ],
        ),
      ]);

      expect(
        dataRows(text).single,
        'gap,BCS,,2026-11-10T08:00:00,2026-11-10T09:10:00,40.00,30.00,,MANUAL',
      );
    });

    test('a session crossing midnight keeps both local dates', () {
      final String text = build(<LogExportItem>[
        item(
          id: 'night',
          plan: 'BCS',
          segments: <(int, int?)>[
            (at(2026, 11, 10, 23, 0), at(2026, 11, 11, 1, 30)),
          ],
        ),
      ]);

      expect(
        dataRows(text).single,
        'night,BCS,,2026-11-10T23:00:00,2026-11-11T01:30:00,'
            '150.00,0.00,,TIMER',
      );
    });

    test('seconds precision becomes two decimal minutes', () {
      final String text = build(<LogExportItem>[
        item(
          id: 'short',
          plan: 'BCS',
          segments: <(int, int?)>[
            (at(2026, 11, 10, 8, 0), at(2026, 11, 10, 8, 0) + 90000),
          ],
        ),
      ]);

      expect(dataRows(text).single, contains(',1.50,'));
    });
  });

  group('formula safety (D9)', () {
    test('prefixes free text that starts with a formula character', () {
      final String text = build(<LogExportItem>[
        item(
          id: 'eq',
          plan: '@BCS',
          subject: '-English',
          note: '=1+1',
          segments: <(int, int?)>[
            (at(2026, 11, 10, 8, 0), at(2026, 11, 10, 9, 0)),
          ],
        ),
        item(
          id: 'dash',
          plan: 'BCS',
          note: '- read ch1',
          segments: <(int, int?)>[
            (at(2026, 11, 10, 10, 0), at(2026, 11, 10, 11, 0)),
          ],
        ),
        item(
          id: 'plus',
          plan: '+BCS',
          note: '+1',
          segments: <(int, int?)>[
            (at(2026, 11, 10, 12, 0), at(2026, 11, 10, 12, 30)),
          ],
        ),
      ]);

      final List<String> rows = dataRows(text);
      expect(rows[0], startsWith("eq,'@BCS,'-English,"));
      expect(rows[0], endsWith(",60.00,0.00,'=1+1,TIMER"));
      expect(rows[1], startsWith('dash,BCS,'));
      expect(rows[1], endsWith(",60.00,0.00,'- read ch1,TIMER"));
      expect(rows[2], startsWith("plus,'+BCS,"));
      expect(rows[2], endsWith(",30.00,0.00,'+1,TIMER"));
    });

    test('leaves ordinary free text and every numeric column alone', () {
      final String text = build(<LogExportItem>[
        item(
          id: 'plain',
          plan: 'BCS',
          subject: 'English',
          note: 'Chapter 3',
          segments: <(int, int?)>[
            (at(2026, 11, 10, 8, 0), at(2026, 11, 10, 9, 0)),
          ],
        ),
      ]);

      expect(
        dataRows(text).single,
        'plain,BCS,English,2026-11-10T08:00:00,2026-11-10T09:00:00,'
            '60.00,0.00,Chapter 3,TIMER',
      );
    });
  });

  group('selection and order', () {
    test('orders oldest first and breaks ties by session id', () {
      final int start = at(2026, 11, 10, 8, 0);
      final String text = build(<LogExportItem>[
        item(
          id: 'later',
          plan: 'BCS',
          segments: <(int, int?)>[(start + hour, start + hour + minute)],
        ),
        item(
          id: 'z',
          plan: 'BCS',
          segments: <(int, int?)>[(start, start + minute)],
        ),
        item(
          id: 'a',
          plan: 'BCS',
          segments: <(int, int?)>[(start, start + minute)],
        ),
      ]);

      expect(
        dataRows(text).map(rowId).toList(),
        <String>['a', 'z', 'later'],
      );
    });

    test('drops RUNNING and PAUSED items', () {
      final String text = build(<LogExportItem>[
        item(
          id: 'done',
          plan: 'BCS',
          segments: <(int, int?)>[
            (at(2026, 11, 10, 8, 0), at(2026, 11, 10, 8, 30)),
          ],
        ),
        item(
          id: 'running',
          plan: 'BCS',
          status: SessionStatus.running,
          segments: <(int, int?)>[(at(2026, 11, 10, 9, 0), null)],
        ),
        item(
          id: 'paused',
          plan: 'BCS',
          status: SessionStatus.paused,
          segments: <(int, int?)>[
            (at(2026, 11, 10, 10, 0), at(2026, 11, 10, 10, 10)),
          ],
        ),
      ]);

      expect(dataRows(text).map(rowId).toList(), <String>['done']);
    });
  });
}
