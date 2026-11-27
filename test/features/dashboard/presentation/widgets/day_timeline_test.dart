@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/dashboard/domain/day_timeline_layout.dart';
import 'package:studymates/features/dashboard/presentation/widgets/day_timeline.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../../support/tz_zone_rules.dart';

late TzZoneRules utc;

int at(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 11, day, hour, minute).millisecondsSinceEpoch;

const double _width = 360;
const Map<String, Color> _colors = <String, Color>{
  'g1': Color(0xFF2266AA),
  'g2': Color(0xFFAA6622),
};

DayTimeline _timeline({
  required Map<String, List<Segment>> sessions,
  required int startMs,
  required int endMs,
}) => DayTimelineLayout.build(
  sessions: sessions,
  rangeStartMs: startMs,
  rangeEndMs: endMs,
);

Widget _host(
  DayTimeline timeline, {
  Map<String, Color> colors = _colors,
  bool reduceMotion = false,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    theme: lightTheme,
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduceMotion,
        textScaler: textScaler,
      ),
      child: Scaffold(
        body: Center(
          child: SizedBox(
            width: _width,
            child: DayTimelineView(
              timeline: timeline,
              blockColors: colors,
              zone: utc,
            ),
          ),
        ),
      ),
    ),
  );
}

Finder _block(String id) => find.byKey(ValueKey<String>('timeline-block-$id'));

String _label(int instantMs) {
  final DateTime wall = utc.toWallClock(instantMs);
  return wall.minute == 0
      ? DateFormat.j().format(wall)
      : DateFormat.jm().format(wall);
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  testWidgets('draws one block per segment at fraction times width', (
    WidgetTester tester,
  ) async {
    final DayTimeline timeline = _timeline(
      sessions: <String, List<Segment>>{
        's1': <Segment>[
          Segment(id: 'g1', startAt: at(10, 8), endAt: at(10, 8, 40)),
          Segment(id: 'g2', startAt: at(10, 9, 10), endAt: at(10, 10)),
        ],
      },
      startMs: at(10, 0),
      endMs: at(11, 0),
    );
    await tester.pumpWidget(_host(timeline));
    await tester.pump(const Duration(milliseconds: 350));

    final Offset origin = tester.getTopLeft(find.byType(DayTimelineView));
    final Rect first = tester.getRect(_block('g1'));
    expect(first.left - origin.dx, closeTo(120, 0.5));
    expect(first.width, closeTo(10, 0.5));
    expect(first.height, kTimelineBlockHeight);

    final Rect second = tester.getRect(_block('g2'));
    expect(second.left - origin.dx, closeTo(137.5, 0.5));
    expect(second.width, closeTo(12.5, 0.5));

    expect(find.byType(DayTimelineView), findsOneWidget);
    expect(find.text(kTimelineContinuesText), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses each block colour from the map', (
    WidgetTester tester,
  ) async {
    final DayTimeline timeline = _timeline(
      sessions: <String, List<Segment>>{
        's1': <Segment>[
          Segment(id: 'g1', startAt: at(10, 8), endAt: at(10, 8, 40)),
          Segment(id: 'g2', startAt: at(10, 9), endAt: at(10, 9, 30)),
        ],
      },
      startMs: at(10, 0),
      endMs: at(11, 0),
    );
    await tester.pumpWidget(_host(timeline));
    await tester.pump(const Duration(milliseconds: 350));

    final DecoratedBox first = tester.widget<DecoratedBox>(_block('g1'));
    final BoxDecoration firstDecoration = first.decoration as BoxDecoration;
    final DecoratedBox second = tester.widget<DecoratedBox>(_block('g2'));
    final BoxDecoration secondDecoration = second.decoration as BoxDecoration;

    expect(firstDecoration.color, _colors['g1']);
    expect(secondDecoration.color, _colors['g2']);
  });

  testWidgets('clips a block past the day end with a square right edge', (
    WidgetTester tester,
  ) async {
    final DayTimeline timeline = _timeline(
      sessions: <String, List<Segment>>{
        's1': <Segment>[
          Segment(id: 'g1', startAt: at(11, 3), endAt: at(11, 5)),
        ],
      },
      startMs: at(10, 4),
      endMs: at(11, 4),
    );
    await tester.pumpWidget(_host(timeline));
    await tester.pump(const Duration(milliseconds: 350));

    final Offset origin = tester.getTopLeft(find.byType(DayTimelineView));
    final Rect block = tester.getRect(_block('g1'));
    expect(block.left - origin.dx, closeTo(345, 0.5));
    expect(block.right - origin.dx, closeTo(360, 0.5));

    final DecoratedBox box = tester.widget<DecoratedBox>(_block('g1'));
    final BorderRadius radius =
        (box.decoration as BoxDecoration).borderRadius! as BorderRadius;
    expect(radius.topRight, Radius.zero);
    expect(radius.bottomRight, Radius.zero);
    expect(radius.topLeft.x, greaterThan(0));

    expect(find.text(kTimelineContinuesText), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('timeline-continues-marker')),
      findsOneWidget,
    );
  });

  testWidgets('a block inside the day keeps rounded right corners', (
    WidgetTester tester,
  ) async {
    final DayTimeline timeline = _timeline(
      sessions: <String, List<Segment>>{
        's1': <Segment>[
          Segment(id: 'g1', startAt: at(10, 8), endAt: at(10, 8, 40)),
        ],
      },
      startMs: at(10, 0),
      endMs: at(11, 0),
    );
    await tester.pumpWidget(_host(timeline));
    await tester.pump(const Duration(milliseconds: 350));

    final DecoratedBox box = tester.widget<DecoratedBox>(_block('g1'));
    final BorderRadius radius =
        (box.decoration as BoxDecoration).borderRadius! as BorderRadius;
    expect(radius.topRight.x, greaterThan(0));
    expect(radius.topRight, radius.bottomRight);
    expect(find.text(kTimelineContinuesText), findsNothing);
  });

  testWidgets('hour labels sit at 0, 25, 50 and 75 percent', (
    WidgetTester tester,
  ) async {
    final int start = at(10, 4);
    final DayTimeline timeline = _timeline(
      sessions: <String, List<Segment>>{
        's1': <Segment>[
          Segment(id: 'g1', startAt: at(10, 8), endAt: at(10, 9)),
        ],
      },
      startMs: start,
      endMs: start + const Duration(hours: 24).inMilliseconds,
    );
    await tester.pumpWidget(_host(timeline));
    await tester.pump(const Duration(milliseconds: 350));

    final List<int> instants = timeline.labelInstantsMs;
    final Offset origin = tester.getTopLeft(find.byType(DayTimelineView));
    for (int i = 0; i < instants.length; i++) {
      final String label = _label(instants[i]);
      expect(find.text(label), findsOneWidget);
      final double centerX = tester.getCenter(find.text(label)).dx - origin.dx;
      final double expected = i == 0
          ? 0
          : _width * DayTimeline.labelFractions[i];
      if (i == 0) {
        expect(tester.getTopLeft(find.text(label)).dx - origin.dx, 0);
      } else {
        expect(centerX, closeTo(expected, 1));
      }
    }
  });

  testWidgets('off-hour labels use the hour and minute format', (
    WidgetTester tester,
  ) async {
    final int start = at(10, 4, 30);
    final DayTimeline timeline = _timeline(
      sessions: <String, List<Segment>>{
        's1': <Segment>[
          Segment(id: 'g1', startAt: at(10, 8), endAt: at(10, 9)),
        ],
      },
      startMs: start,
      endMs: start + const Duration(hours: 24).inMilliseconds,
    );
    await tester.pumpWidget(_host(timeline));
    await tester.pump(const Duration(milliseconds: 350));

    final String first = _label(start);
    expect(find.text(first), findsOneWidget);
  });

  testWidgets('a short segment keeps a visible minimum width', (
    WidgetTester tester,
  ) async {
    final DayTimeline timeline = _timeline(
      sessions: <String, List<Segment>>{
        's1': <Segment>[
          Segment(id: 'g1', startAt: at(10, 23, 59), endAt: at(11, 0)),
        ],
      },
      startMs: at(10, 0),
      endMs: at(11, 0),
    );
    await tester.pumpWidget(_host(timeline));
    await tester.pump(const Duration(milliseconds: 350));

    final Offset origin = tester.getTopLeft(find.byType(DayTimelineView));
    final Rect block = tester.getRect(_block('g1'));
    expect(block.width, kTimelineMinBlockWidth);
    expect(block.right - origin.dx, closeTo(360, 0.01));
  });

  testWidgets('renders nothing when the day has no blocks', (
    WidgetTester tester,
  ) async {
    final DayTimeline timeline = _timeline(
      sessions: const <String, List<Segment>>{},
      startMs: at(10, 0),
      endMs: at(11, 0),
    );
    await tester.pumpWidget(_host(timeline));

    expect(tester.getSize(find.byType(DayTimelineView)).height, 0);
    expect(find.text(kTimelineContinuesText), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('announces a readable summary and hides block semantics', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final DayTimeline timeline = _timeline(
      sessions: <String, List<Segment>>{
        's1': <Segment>[
          Segment(id: 'g1', startAt: at(10, 8), endAt: at(10, 8, 40)),
          Segment(id: 'g2', startAt: at(10, 9, 30), endAt: at(10, 10)),
        ],
      },
      startMs: at(10, 0),
      endMs: at(11, 0),
    );
    await tester.pumpWidget(_host(timeline));
    await tester.pump(const Duration(milliseconds: 350));

    expect(
      tester.getSemantics(find.byType(DayTimelineView)).label,
      'Timeline of the day: 2 study blocks from '
      '${_label(at(10, 8))} to ${_label(at(10, 10))}',
    );
    handle.dispose();
  });

  testWidgets('renders labels at text scale 1.3 without overflow', (
    WidgetTester tester,
  ) async {
    final int start = at(10, 4);
    final DayTimeline timeline = _timeline(
      sessions: <String, List<Segment>>{
        's1': <Segment>[
          Segment(id: 'g1', startAt: at(11, 3), endAt: at(11, 5)),
        ],
      },
      startMs: start,
      endMs: at(11, 4),
    );
    await tester.pumpWidget(
      _host(timeline, textScaler: const TextScaler.linear(1.3)),
    );
    await tester.pump(const Duration(milliseconds: 350));

    expect(tester.takeException(), isNull);
    expect(find.text(kTimelineContinuesText), findsOneWidget);
  });

  testWidgets('reduced motion draws the final blocks immediately', (
    WidgetTester tester,
  ) async {
    final DayTimeline timeline = _timeline(
      sessions: <String, List<Segment>>{
        's1': <Segment>[
          Segment(id: 'g1', startAt: at(10, 8), endAt: at(10, 8, 40)),
        ],
      },
      startMs: at(10, 0),
      endMs: at(11, 0),
    );
    await tester.pumpWidget(_host(timeline, reduceMotion: true));
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.getSize(_block('g1')).width, closeTo(10, 0.5));
    expect(tester.takeException(), isNull);
  });
}
