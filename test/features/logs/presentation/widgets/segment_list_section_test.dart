@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/logs/domain/draft_validation.dart';
import 'package:studymates/features/logs/domain/session_draft.dart';
import 'package:studymates/features/logs/presentation/widgets/segment_list_section.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../../support/tz_zone_rules.dart';

late TzZoneRules zone;

int at(int day, int hour, int minute) =>
    zone.fromWallClock(DateOnly(2026, 11, day), hour * 60 + minute);

DraftSegment seg(
  String key,
  int startHour,
  int startMinute,
  int endHour,
  int endMinute, {
  int startDay = 10,
  int endDay = 10,
}) => DraftSegment(
  key: key,
  startMs: at(startDay, startHour, startMinute),
  endMs: at(endDay, endHour, endMinute),
);

List<DraftSegment> threeSegments() => <DraftSegment>[
  seg('s1', 8, 0, 8, 40),
  seg('s2', 9, 10, 9, 40),
  seg('s3', 9, 45, 10, 15),
];

Widget host({
  required List<DraftSegment> segments,
  List<DraftIssue> issues = const <DraftIssue>[],
  bool readOnly = false,
  ValueChanged<DraftSegment>? onEdit,
  ValueChanged<String>? onDelete,
  ValueChanged<String>? onMerge,
  VoidCallback? onAdd,
  ThemeData? theme,
  double width = 360,
  double textScale = 1,
}) {
  return MaterialApp(
    theme: theme ?? lightTheme,
    builder: (BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          width: width,
          child: SegmentListSection(
            segments: segments,
            zone: zone,
            issues: issues,
            readOnly: readOnly,
            onEdit: onEdit,
            onDelete: onDelete,
            onMerge: onMerge,
            onAdd: onAdd,
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    zone = TzZoneRules(tz.UTC);
  });

  testWidgets('starts collapsed with the summary and expands to the rows', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(segments: threeSegments()));

    expect(find.text('3 segments · 8:00 – 10:15'), findsOneWidget);
    expect(find.text('8:00 → 8:40 (40m)'), findsNothing);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);

    await tester.tap(find.text('3 segments · 8:00 – 10:15'));
    await tester.pumpAndSettle();

    expect(find.text('8:00 → 8:40 (40m)'), findsOneWidget);
    expect(find.text('9:10 → 9:40 (30m)'), findsOneWidget);
    expect(find.text('9:45 → 10:15 (30m)'), findsOneWidget);
    expect(find.text('Paused 30m'), findsOneWidget);
    expect(find.text('Paused 5m'), findsOneWidget);
    expect(find.byIcon(Icons.expand_less), findsOneWidget);

    await tester.tap(find.text('3 segments · 8:00 – 10:15'));
    await tester.pumpAndSettle();
    expect(find.text('8:00 → 8:40 (40m)'), findsNothing);
  });

  testWidgets('a single segment is expanded and cannot be removed', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(segments: <DraftSegment>[seg('s1', 8, 0, 8, 40)], onDelete: (_) {}),
    );

    expect(find.text('1 segment · 8:00 – 8:40'), findsNothing);
    expect(find.text('8:00 → 8:40 (40m)'), findsOneWidget);
    expect(find.text(kLastSegmentHelper), findsOneWidget);
    expect(find.byTooltip('Delete segment'), findsNothing);
    expect(find.byType(Dismissible), findsNothing);
  });

  testWidgets('tapping a row passes it to onEdit', (WidgetTester tester) async {
    DraftSegment? edited;
    await tester.pumpWidget(
      host(segments: threeSegments(), onEdit: (DraftSegment s) => edited = s),
    );
    await tester.tap(find.text('3 segments · 8:00 – 10:15'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('9:10 → 9:40 (30m)'));
    expect(edited?.key, 's2');
  });

  testWidgets('the delete icon removes its row', (WidgetTester tester) async {
    final List<String> deleted = <String>[];
    await tester.pumpWidget(
      host(segments: threeSegments(), onDelete: deleted.add),
    );
    await tester.tap(find.text('3 segments · 8:00 – 10:15'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete segment').first);
    expect(deleted, <String>['s1']);
  });

  testWidgets('swiping a row end-to-start deletes it', (
    WidgetTester tester,
  ) async {
    final List<String> deleted = <String>[];
    await tester.pumpWidget(
      host(segments: threeSegments(), onDelete: deleted.add),
    );
    await tester.tap(find.text('3 segments · 8:00 – 10:15'));
    await tester.pumpAndSettle();

    await tester.drag(
      find.text('8:00 → 8:40 (40m)'),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(deleted, <String>['s1']);
  });

  testWidgets('Remove pause merges the earlier segment', (
    WidgetTester tester,
  ) async {
    final List<String> merged = <String>[];
    await tester.pumpWidget(
      host(segments: threeSegments(), onMerge: merged.add),
    );
    await tester.tap(find.text('3 segments · 8:00 – 10:15'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(kRemovePauseLabel).first);
    expect(merged, <String>['s1']);
  });

  testWidgets('segment issues sit under their row, session ones in a card', (
    WidgetTester tester,
  ) async {
    const DraftIssue segmentIssue = DraftIssue(
      code: 'E_END_BEFORE_START',
      message: 'End time must be after start time.',
      segmentKey: 's2',
    );
    const DraftIssue sessionIssue = DraftIssue(
      code: 'E_OVERLAP',
      message: 'This overlaps your session on Tue 10 Nov, 9:00 AM-9:30 AM.',
    );
    await tester.pumpWidget(
      host(
        segments: threeSegments(),
        issues: const <DraftIssue>[segmentIssue, sessionIssue],
      ),
    );

    expect(
      find.text('This overlaps your session on Tue 10 Nov, 9:00 AM-9:30 AM.'),
      findsOneWidget,
    );
    expect(find.text('End time must be after start time.'), findsNothing);

    await tester.tap(find.text('3 segments · 8:00 – 10:15'));
    await tester.pumpAndSettle();
    expect(find.text('End time must be after start time.'), findsOneWidget);
  });

  testWidgets('read-only hides every action and ignores taps', (
    WidgetTester tester,
  ) async {
    bool edited = false;
    bool added = false;
    await tester.pumpWidget(
      host(
        segments: threeSegments(),
        readOnly: true,
        onEdit: (_) => edited = true,
        onDelete: (_) {},
        onMerge: (_) {},
        onAdd: () => added = true,
      ),
    );

    expect(find.text(kAddSegmentLabel), findsNothing);
    expect(find.byTooltip('Delete segment'), findsNothing);
    expect(find.byType(Dismissible), findsNothing);

    await tester.tap(find.text('3 segments · 8:00 – 10:15'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('9:10 → 9:40 (30m)'));
    expect(edited, isFalse);
    expect(find.text(kRemovePauseLabel), findsNothing);
    expect(added, isFalse);
  });

  testWidgets('prefixes a segment that falls on another date', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        segments: <DraftSegment>[
          seg('s1', 23, 50, 23, 59),
          seg('s2', 0, 5, 0, 40, startDay: 11, endDay: 11),
        ],
      ),
    );
    await tester.tap(find.text('2 segments · 23:50 – 0:40'));
    await tester.pumpAndSettle();

    expect(find.text('23:50 → 23:59 (9m)'), findsOneWidget);
    expect(find.text('Wed 11 Nov 0:05 → 0:40 (35m)'), findsOneWidget);
  });

  testWidgets('Add segment calls onAdd', (WidgetTester tester) async {
    int added = 0;
    await tester.pumpWidget(
      host(
        segments: <DraftSegment>[seg('s1', 8, 0, 8, 40)],
        onAdd: () => added++,
      ),
    );
    await tester.tap(find.text(kAddSegmentLabel));
    expect(added, 1);
  });

  testWidgets('lays out expanded at 320dp with text scale 1.3', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        segments: threeSegments(),
        width: 320,
        textScale: 1.3,
        onEdit: (_) {},
        onDelete: (_) {},
        onMerge: (_) {},
        onAdd: () {},
      ),
    );
    await tester.tap(find.text('3 segments · 8:00 – 10:15'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.text(kRemovePauseLabel).first).height,
      greaterThan(0),
    );
  });

  testWidgets('renders in the dark theme', (WidgetTester tester) async {
    await tester.pumpWidget(host(segments: threeSegments(), theme: darkTheme));
    expect(find.text('3 segments · 8:00 – 10:15'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
