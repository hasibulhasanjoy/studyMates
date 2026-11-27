@Timeout(Duration(seconds: 20))
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/onboarding/presentation/widgets/day_start_step.dart';

Future<void> pumpDayStartStep(
  WidgetTester tester, {
  required int minutes,
  ValueChanged<int>? onChanged,
  OnboardingTimePicker? pickTime,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: DayStartStep(
            minutes: minutes,
            onChanged: onChanged ?? (_) {},
            pickTime:
                pickTime ??
                ({required context, required initialTime}) async => null,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows 12:00 AM and the hints by default', (
    WidgetTester tester,
  ) async {
    await pumpDayStartStep(tester, minutes: 0);

    expect(find.text('When does your day start?'), findsOneWidget);
    expect(find.text('12:00 AM'), findsOneWidget);
    expect(
      find.text(
        'Studying past midnight? Set when your day starts, so late-night '
        'sessions count toward the day they began.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Sessions count toward the day they start.'),
      findsOneWidget,
    );
  });

  testWidgets('shows 4:00 AM for 240 minutes', (WidgetTester tester) async {
    await pumpDayStartStep(tester, minutes: 240);

    expect(find.text('4:00 AM'), findsOneWidget);
  });

  testWidgets('tapping the tile opens the picker and saves the minutes', (
    WidgetTester tester,
  ) async {
    final List<int> saved = <int>[];
    TimeOfDay? initial;
    bool opened = false;

    await pumpDayStartStep(
      tester,
      minutes: 0,
      onChanged: saved.add,
      pickTime: ({required context, required initialTime}) async {
        opened = true;
        initial = initialTime;
        return const TimeOfDay(hour: 4, minute: 0);
      },
    );

    await tester.tap(find.byKey(const Key('onboarding_day_start_tile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(opened, isTrue);
    expect(initial, const TimeOfDay(hour: 0, minute: 0));
    expect(saved, <int>[240]);
  });

  testWidgets('cancelling the picker saves nothing', (
    WidgetTester tester,
  ) async {
    final List<int> saved = <int>[];
    await pumpDayStartStep(
      tester,
      minutes: 240,
      onChanged: saved.add,
      pickTime: ({required context, required initialTime}) async => null,
    );

    await tester.tap(find.byKey(const Key('onboarding_day_start_tile')));
    await tester.pump();

    expect(saved, isEmpty);
  });
}
