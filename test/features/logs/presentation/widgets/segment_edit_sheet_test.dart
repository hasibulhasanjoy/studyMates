@Timeout(Duration(seconds: 30))
library;

import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/domain/time/date_only.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/logs/domain/session_draft.dart';
import 'package:studymates/features/logs/presentation/segment_field_pickers.dart';
import 'package:studymates/features/logs/presentation/widgets/segment_edit_sheet.dart';
import 'package:studymates/features/timer/domain/validation_error.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../../support/tz_zone_rules.dart';

late TzZoneRules zone;

int at(int day, int hour, int minute, {int second = 0}) => zone.fromWallClock(
  DateOnly(2026, 11, day),
  hour * 60 + minute,
) +
    second * 1000;

DraftSegment segment({int startSecond = 0, int endSecond = 0}) => DraftSegment(
  key: 'seg-1',
  startMs: at(10, 8, 0, second: startSecond),
  endMs: at(10, 8, 40, second: endSecond),
);

Future<void> openSheet(
  WidgetTester tester, {
  DraftSegment? edited,
  DateFieldPicker? datePicker,
  List<TimeOfDay>? times,
  void Function(DraftSegment?)? onClosed,
  ThemeData? theme,
  double textScale = 1,
}) async {
  final Queue<TimeOfDay> queue = Queue<TimeOfDay>.of(times ?? <TimeOfDay>[]);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        zoneRulesProvider.overrideWithValue(zone),
        dateFieldPickerProvider.overrideWithValue(
          datePicker ??
              (BuildContext context, DateTime initial) async => null,
        ),
        timeFieldPickerProvider.overrideWithValue(
          (BuildContext context, TimeOfDay initial) async =>
              queue.isEmpty ? null : queue.removeFirst(),
        ),
      ],
      child: MaterialApp(
        theme: theme ?? lightTheme,
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => Center(
              child: TextButton(
                onPressed: () async {
                  final DraftSegment? result = await showSegmentEditSheet(
                    context,
                    segment: edited ?? segment(),
                  );
                  onClosed?.call(result);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    zone = TzZoneRules(tz.UTC);
  });

  testWidgets('shows the four fields with the segment values', (
    WidgetTester tester,
  ) async {
    await openSheet(tester);

    expect(find.text('Edit segment'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('End'), findsOneWidget);
    expect(find.text('Tue 10 Nov'), findsNWidgets(2));
    expect(find.text('8:00'), findsOneWidget);
    expect(find.text('8:40'), findsOneWidget);
    expect(find.text('Date'), findsNWidgets(2));
    expect(find.text('Time'), findsNWidgets(2));
  });

  testWidgets('Cancel closes without a result', (WidgetTester tester) async {
    DraftSegment? result;
    bool closed = false;
    await openSheet(
      tester,
      onClosed: (DraftSegment? value) {
        result = value;
        closed = true;
      },
    );

    await tester.tap(find.byKey(kSegmentCancelKey));
    await tester.pumpAndSettle();

    expect(closed, isTrue);
    expect(result, isNull);
    expect(find.text('Edit segment'), findsNothing);
  });

  testWidgets('Done returns the segment with seconds zeroed', (
    WidgetTester tester,
  ) async {
    DraftSegment? result;
    await openSheet(
      tester,
      edited: segment(startSecond: 30, endSecond: 45),
      onClosed: (DraftSegment? value) => result = value,
    );

    await tester.tap(find.byKey(kSegmentDoneKey));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.startMs, at(10, 8, 0));
    expect(result!.endMs, at(10, 8, 40));
    expect(result!.key, 'seg-1');
  });

  testWidgets('picking the start date updates only that date', (
    WidgetTester tester,
  ) async {
    await openSheet(
      tester,
      datePicker: (BuildContext context, DateTime initial) async {
        expect(initial.year, 2026);
        expect(initial.month, 11);
        expect(initial.day, 10);
        return DateTime(2026, 11, 11);
      },
    );

    await tester.tap(find.byKey(kSegmentStartDateKey));
    await tester.pumpAndSettle();

    expect(find.text('Wed 11 Nov'), findsOneWidget);
    expect(find.text('Tue 10 Nov'), findsOneWidget);
    expect(find.text('8:00'), findsOneWidget);
    expect(find.text('8:40'), findsOneWidget);
  });

  testWidgets('picking both times produces the new range', (
    WidgetTester tester,
  ) async {
    DraftSegment? result;
    await openSheet(
      tester,
      times: <TimeOfDay>[
        const TimeOfDay(hour: 9, minute: 30),
        const TimeOfDay(hour: 10, minute: 45),
      ],
      onClosed: (DraftSegment? value) => result = value,
    );

    await tester.tap(find.byKey(kSegmentStartTimeKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(kSegmentEndTimeKey));
    await tester.pumpAndSettle();

    expect(find.text('9:30'), findsOneWidget);
    expect(find.text('10:45'), findsOneWidget);

    await tester.tap(find.byKey(kSegmentDoneKey));
    await tester.pumpAndSettle();

    expect(result!.startMs, at(10, 9, 30));
    expect(result!.endMs, at(10, 10, 45));
  });

  testWidgets('an end before the start disables Done and explains why', (
    WidgetTester tester,
  ) async {
    bool closed = false;
    await openSheet(
      tester,
      times: <TimeOfDay>[const TimeOfDay(hour: 7, minute: 0)],
      onClosed: (DraftSegment? value) => closed = true,
    );

    await tester.tap(find.byKey(kSegmentEndTimeKey));
    await tester.pumpAndSettle();

    expect(find.text(ValidationCode.eEndBeforeStart.template), findsOneWidget);
    final FilledButton done = tester.widget<FilledButton>(
      find.byKey(kSegmentDoneKey),
    );
    expect(done.onPressed, isNull);

    await tester.tap(find.byKey(kSegmentDoneKey));
    await tester.pumpAndSettle();
    expect(closed, isFalse);
  });

  testWidgets('lays out at 320dp with text scale 1.3', (
    WidgetTester tester,
  ) async {
    await openSheet(tester, textScale: 1.3);

    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byKey(kSegmentDoneKey)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byKey(kSegmentStartDateKey)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byKey(kSegmentStartTimeKey)).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('renders in the dark theme', (WidgetTester tester) async {
    await openSheet(tester, theme: darkTheme);
    expect(find.text('Edit segment'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
