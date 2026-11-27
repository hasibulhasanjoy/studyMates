@Timeout(Duration(seconds: 20))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/settings/presentation/widgets/day_start_tile.dart';

Future<void> pumpTile(
  WidgetTester tester, {
  required int minutes,
  required ValueChanged<int> onChanged,
  required DayStartTimePicker pickTime,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Scaffold(
        body: DayStartTile(
          minutes: minutes,
          onChanged: onChanged,
          pickTime: pickTime,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the current time and the subtitle', (
    WidgetTester tester,
  ) async {
    await pumpTile(
      tester,
      minutes: 0,
      onChanged: (_) {},
      pickTime: ({required context, required initialTime}) async => null,
    );

    expect(find.text('Day starts at'), findsOneWidget);
    expect(find.text('12:00 AM'), findsOneWidget);
    expect(
      find.text('Sessions count toward the day they start.'),
      findsOneWidget,
    );
  });

  testWidgets('picking the same time shows no warning and saves nothing', (
    WidgetTester tester,
  ) async {
    final List<int> saved = <int>[];
    TimeOfDay? initial;

    await pumpTile(
      tester,
      minutes: 240,
      onChanged: saved.add,
      pickTime: ({required context, required initialTime}) async {
        initial = initialTime;
        return initialTime;
      },
    );

    await tester.tap(find.text('Day starts at'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(initial, const TimeOfDay(hour: 4, minute: 0));
    expect(find.byType(AlertDialog), findsNothing);
    expect(saved, isEmpty);
  });

  testWidgets('cancelling the picker saves nothing', (
    WidgetTester tester,
  ) async {
    final List<int> saved = <int>[];
    await pumpTile(
      tester,
      minutes: 0,
      onChanged: saved.add,
      pickTime: ({required context, required initialTime}) async => null,
    );

    await tester.tap(find.text('Day starts at'));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(saved, isEmpty);
  });

  testWidgets('a new time warns; Cancel saves nothing', (
    WidgetTester tester,
  ) async {
    final List<int> saved = <int>[];
    await pumpTile(
      tester,
      minutes: 0,
      onChanged: saved.add,
      pickTime: ({required context, required initialTime}) async =>
          const TimeOfDay(hour: 4, minute: 0),
    );

    await tester.tap(find.text('Day starts at'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.text('This will regroup your existing history.'),
      findsOneWidget,
    );
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(saved, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a new time warns; Change saves hour * 60 + minute once', (
    WidgetTester tester,
  ) async {
    final List<int> saved = <int>[];
    await pumpTile(
      tester,
      minutes: 0,
      onChanged: saved.add,
      pickTime: ({required context, required initialTime}) async =>
          const TimeOfDay(hour: 4, minute: 0),
    );

    await tester.tap(find.text('Day starts at'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.text('This will regroup your existing history.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Change'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(saved, <int>[240]);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
