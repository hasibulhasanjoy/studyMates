@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/dashboard/domain/stats_result.dart';
import 'package:studymates/features/dashboard/presentation/widgets/day_session_tile.dart';
import 'package:studymates/features/logs/presentation/log_formatters.dart';
import 'package:studymates/features/logs/presentation/widgets/log_session_row.dart';
import 'package:studymates/features/plans/domain/subject_color.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

import '../../../../support/tz_zone_rules.dart';

late TzZoneRules utc;

int at(int year, int month, int day, int hour, int minute) {
  return utc.fromWallClock(DateOnly(year, month, day), hour * 60 + minute);
}

DaySessionEntry entry({
  String id = 's1',
  String planId = 'p1',
  String planName = 'Plan Alpha',
  int planColor = 0xFF5B5BD6,
  String? subjectId,
  String? subjectName,
  int? subjectColor,
  required int startedAtMs,
  required int endedAtMs,
  required int durationMs,
  String? note,
  SessionSource source = SessionSource.timer,
  bool needsReview = false,
  List<Segment>? segments,
  bool continuesPastDayEnd = false,
}) {
  return DaySessionEntry(
    id: id,
    planId: planId,
    planName: planName,
    planColor: planColor,
    subjectId: subjectId,
    subjectName: subjectName,
    subjectColor: subjectColor,
    startedAtMs: startedAtMs,
    endedAtMs: endedAtMs,
    durationMs: durationMs,
    note: note,
    source: source,
    needsReview: needsReview,
    segments: segments ?? <Segment>[
      Segment(
        id: '$id-seg-0',
        startAt: startedAtMs,
        endAt: endedAtMs,
      ),
    ],
    continuesPastDayEnd: continuesPastDayEnd,
  );
}

Future<void> pumpTile(
  WidgetTester tester, {
  required DaySessionEntry item,
  ZoneRules? zone,
  VoidCallback? onTap,
  double width = 360,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: DaySessionTile(
              key: const Key('tile'),
              item: item,
              zone: zone ?? utc,
              onTap: onTap,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  testWidgets('renders plan, subject, range, duration and note', (
    WidgetTester tester,
  ) async {
    final int start = at(2026, 11, 10, 8, 0);
    final DaySessionEntry item = entry(
      subjectId: 'math',
      subjectName: 'Math',
      subjectColor: 0xFF00AA00,
      startedAtMs: start,
      endedAtMs: at(2026, 11, 10, 10, 15),
      durationMs: const Duration(minutes: 100).inMilliseconds,
      note: 'Chapter 4 exercises',
      source: SessionSource.manual,
      needsReview: true,
      segments: <Segment>[
        Segment(
          id: 's1-seg-0',
          startAt: at(2026, 11, 10, 8, 0),
          endAt: at(2026, 11, 10, 8, 40),
        ),
        Segment(
          id: 's1-seg-1',
          startAt: at(2026, 11, 10, 9, 0),
          endAt: at(2026, 11, 10, 9, 30),
        ),
        Segment(
          id: 's1-seg-2',
          startAt: at(2026, 11, 10, 9, 45),
          endAt: at(2026, 11, 10, 10, 15),
        ),
      ],
    );

    await pumpTile(tester, item: item);

    expect(
      find.text('Plan Alpha $kLogBreadcrumbSeparator Math'),
      findsOneWidget,
    );
    expect(
      find.text('8:00 AM – 10:15 AM · 1h 40m'),
      findsOneWidget,
    );
    expect(find.text('Chapter 4 exercises'), findsOneWidget);
    expect(find.text(kLogManualBadgeLabel), findsOneWidget);
    expect(find.text(kLogNeedsReviewBadgeLabel), findsOneWidget);
    expect(find.text(kDayContinuesLabel), findsNothing);

    final semantics = tester.getSemantics(
      find.byKey(const Key('tile')),
    );
    expect(semantics.label, contains('Plan Alpha'));
    expect(semantics.label, contains('Chapter 4 exercises'));

    expect(tester.takeException(), isNull);
  });

  testWidgets('uses the injected zone for the time range', (
    WidgetTester tester,
  ) async {
    final TzZoneRules dhaka = TzZoneRules(tz.getLocation('Asia/Dhaka'));
    final DaySessionEntry item = entry(
      startedAtMs: at(2026, 11, 10, 2, 0),
      endedAtMs: at(2026, 11, 10, 3, 30),
      durationMs: const Duration(minutes: 90).inMilliseconds,
    );

    await pumpTile(tester, item: item, zone: dhaka);

    expect(
      find.text('8:00 AM – 9:30 AM · 1h 30m'),
      findsOneWidget,
    );
  });

  testWidgets('shows the exact continues label only when flagged', (
    WidgetTester tester,
  ) async {
    bool tapped = false;
    final DaySessionEntry item = entry(
      startedAtMs: at(2026, 11, 10, 22, 0),
      endedAtMs: at(2026, 11, 11, 1, 0),
      durationMs: const Duration(hours: 3).inMilliseconds,
      continuesPastDayEnd: true,
    );

    await pumpTile(tester, item: item, onTap: () => tapped = true);

    expect(find.text('Plan Alpha'), findsOneWidget);
    expect(find.text(kDayContinuesLabel), findsOneWidget);
    expect(find.text(kLogManualBadgeLabel), findsNothing);
    expect(find.text(kLogNeedsReviewBadgeLabel), findsNothing);

    final Color expectedDot = Color(
      subjectDisplayColor(0xFF5B5BD6, null),
    );
    final Iterable<Container> containers = tester
        .widgetList<Container>(find.byType(Container));
    expect(
      containers.any(
        (Container c) =>
            c.decoration is BoxDecoration &&
            (c.decoration! as BoxDecoration).color == expectedDot,
      ),
      isTrue,
    );

    await tester.tap(find.byKey(const Key('tile')));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets('long text ellipsizes at 320 without overflowing', (
    WidgetTester tester,
  ) async {
    const String longNote =
        'A very long note that keeps going and going and should never wrap '
        'onto a second line in the Day list';
    final DaySessionEntry item = entry(
      planName: 'An Extremely Long Plan Name That Needs Ellipsis',
      subjectName: 'An Extremely Long Subject Name As Well',
      startedAtMs: at(2026, 11, 10, 9, 0),
      endedAtMs: at(2026, 11, 10, 9, 30),
      durationMs: const Duration(minutes: 30).inMilliseconds,
      note: longNote,
    );

    await pumpTile(tester, item: item, width: 320);

    final Text title = tester.widget<Text>(
      find.text(
        'An Extremely Long Plan Name That Needs Ellipsis '
        '$kLogBreadcrumbSeparator An Extremely Long Subject Name As Well',
      ),
    );
    expect(title.maxLines, 1);
    expect(title.overflow, TextOverflow.ellipsis);

    final Text note = tester.widget<Text>(find.text(longNote));
    expect(note.maxLines, 1);
    expect(note.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });
}
