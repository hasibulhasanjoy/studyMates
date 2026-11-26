@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:studymates/core/domain/time/zone_rules.dart';
import 'package:studymates/core/filters/presentation/resolved_filter_provider.dart';
import 'package:studymates/core/filters/presentation/session_filter_bar.dart';
import 'package:studymates/core/filters/presentation/session_filter_notifier.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/settings/presentation/settings_providers.dart';
import 'package:studymates/features/timer/data/timer_providers.dart';
import 'package:studymates/features/timer/presentation/providers/today_providers.dart';

import '../../../helpers/fake_clock.dart';
import '../../../support/filter_fixture.dart';
import '../../../support/tz_zone_rules.dart';

DateTime date(int day) => DateTime(2026, 11, day);

/// Pumps the bar with fake plan/subject streams and a fake range picker.
class BarHarness {
  BarHarness({required this.utc});

  final ZoneRules utc;
  final List<(DateTimeRange?, DateTime)> pickerCalls =
      <(DateTimeRange?, DateTime)>[];
  DateTimeRange? nextRange;

  Future<void> pump(
    WidgetTester tester, {
    FilterTarget target = FilterTarget.log,
    bool showDateRange = true,
    List<Plan>? plans,
    List<Subject>? subjects,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          filterPlansProvider.overrideWith(
            (Ref ref) =>
                Stream<List<Plan>>.value(plans ?? fixturePlans()),
          ),
          filterSubjectsProvider.overrideWith(
            (Ref ref) =>
                Stream<List<Subject>>.value(subjects ?? fixtureSubjects()),
          ),
          dayStartMinutesProvider.overrideWithValue(0),
          zoneRulesProvider.overrideWithValue(utc),
          clockProvider.overrideWithValue(
            FakeClock(DateTime.utc(2026, 11, 12, 12).millisecondsSinceEpoch).call,
          ),
          dateRangeFilterPickerProvider.overrideWithValue(
            (BuildContext context, DateTimeRange? initial, DateTime currentDay) {
              pickerCalls.add((initial, currentDay));
              return Future<DateTimeRange?>.value(nextRange);
            },
          ),
        ],
        child: MaterialApp(
          theme: lightTheme,
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: Column(
              children: <Widget>[
                SessionFilterBar(
                  target: target,
                  showDateRange: showDateRange,
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(
        tester.element(find.byType(SessionFilterBar)),
      );

  Future<void> openSheet(WidgetTester tester, Key chip) async {
    await tester.tap(find.byKey(chip));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }
}

bool chipSelected(WidgetTester tester, Key key) {
  return tester.widget<FilterChip>(find.byKey(key)).selected;
}

String chipLabel(WidgetTester tester, Key key) {
  final FilterChip chip = tester.widget<FilterChip>(find.byKey(key));
  return (chip.label as Text).data!;
}

void main() {
  late ZoneRules utc;

  setUpAll(() {
    tzdata.initializeTimeZones();
    utc = TzZoneRules(tz.UTC);
  });

  group('T-33 SessionFilterBar', () {
    testWidgets('renders All, Plan, Subject and Date chips by default', (
      tester,
    ) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(tester);

      expect(find.byKey(const Key('filter_chip_all')), findsOneWidget);
      expect(find.byKey(const Key('filter_chip_plan')), findsOneWidget);
      expect(find.byKey(const Key('filter_chip_subject')), findsOneWidget);
      expect(find.byKey(const Key('filter_chip_date')), findsOneWidget);
      expect(chipSelected(tester, const Key('filter_chip_all')), isTrue);
      expect(chipSelected(tester, const Key('filter_chip_plan')), isFalse);
      expect(chipSelected(tester, const Key('filter_chip_subject')), isFalse);
      expect(chipSelected(tester, const Key('filter_chip_date')), isFalse);
      expect(chipLabel(tester, const Key('filter_chip_plan')), 'Plan');
      expect(chipLabel(tester, const Key('filter_chip_subject')), 'Subject');
      expect(chipLabel(tester, const Key('filter_chip_date')), 'Date');
    });

    testWidgets('the Stats bar hides the date chip', (tester) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(
        tester,
        target: FilterTarget.stats,
        showDateRange: false,
      );

      expect(find.byKey(const Key('filter_chip_date')), findsNothing);
      expect(find.byKey(const Key('filter_bar_stats')), findsOneWidget);
    });

    testWidgets('picking a plan sets the scope and updates the chip', (
      tester,
    ) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(tester);

      await harness.openSheet(tester, const Key('filter_chip_plan'));
      await tester.tap(find.byKey(const Key('filter_plan_$kBcsPlanId')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      final ProviderContainer container = harness.container(tester);
      expect(container.read(logFilterProvider).planId, kBcsPlanId);
      expect(chipLabel(tester, const Key('filter_chip_plan')), 'BCS');
      expect(chipSelected(tester, const Key('filter_chip_plan')), isTrue);
      expect(chipSelected(tester, const Key('filter_chip_all')), isFalse);
    });

    testWidgets('picking a subject sets the subject and keeps the plan chip off',
        (tester) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(tester);

      await harness.openSheet(tester, const Key('filter_chip_subject'));
      await tester.tap(find.byKey(const Key('filter_subject_$kBcsEnglishId')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      final ProviderContainer container = harness.container(tester);
      expect(container.read(logFilterProvider).subjectId, kBcsEnglishId);
      expect(chipLabel(tester, const Key('filter_chip_subject')), 'English');
      expect(chipSelected(tester, const Key('filter_chip_subject')), isTrue);
      expect(chipSelected(tester, const Key('filter_chip_plan')), isFalse);
      expect(chipLabel(tester, const Key('filter_chip_plan')), 'Plan');
    });

    testWidgets('All clears both the scope and the date range', (tester) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(tester);
      final ProviderContainer container = harness.container(tester);
      container.read(logFilterProvider.notifier)
        ..selectPlan(kBcsPlanId)
        ..setDateRange(date(10), date(11));
      await tester.pump();

      expect(chipSelected(tester, const Key('filter_chip_all')), isFalse);
      expect(chipLabel(tester, const Key('filter_chip_date')), '10 Nov – 11 Nov');

      await tester.tap(find.byKey(const Key('filter_chip_all')));
      await tester.pump();

      expect(container.read(logFilterProvider).isEmpty, isTrue);
      expect(chipSelected(tester, const Key('filter_chip_all')), isTrue);
      expect(chipSelected(tester, const Key('filter_chip_date')), isFalse);
    });

    testWidgets('the date chip opens the picker and applies the range', (
      tester,
    ) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(tester);
      harness.nextRange = DateTimeRange(
        start: date(10),
        end: date(11),
      );

      await tester.tap(find.byKey(const Key('filter_chip_date')));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      final ProviderContainer container = harness.container(tester);
      expect(harness.pickerCalls.single.$1, isNull);
      expect(harness.pickerCalls.single.$2, DateTime.utc(2026, 11, 12, 12));
      expect(container.read(logFilterProvider).fromDay, date(10));
      expect(container.read(logFilterProvider).toDay, date(11));
      expect(chipLabel(tester, const Key('filter_chip_date')), '10 Nov – 11 Nov');
      expect(chipSelected(tester, const Key('filter_chip_date')), isTrue);
      expect(chipSelected(tester, const Key('filter_chip_all')), isFalse);
    });

    testWidgets('the picker receives the current range as its initial value', (
      tester,
    ) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(tester);
      final ProviderContainer container = harness.container(tester);
      container.read(logFilterProvider.notifier).setDateRange(date(10), date(11));
      await tester.pump();
      harness.nextRange = DateTimeRange(start: date(11), end: date(11));

      await tester.tap(find.byKey(const Key('filter_chip_date')));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      final DateTimeRange initial = harness.pickerCalls.single.$1!;
      expect(initial.start, date(10));
      expect(initial.end, date(11));
      expect(container.read(logFilterProvider).fromDay, date(11));
      expect(container.read(logFilterProvider).toDay, date(11));
      expect(chipLabel(tester, const Key('filter_chip_date')), '11 Nov');
    });

    testWidgets('dismissing the picker keeps the current range', (
      tester,
    ) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(tester);
      final ProviderContainer container = harness.container(tester);
      container.read(logFilterProvider.notifier).setDateRange(date(10), date(11));
      await tester.pump();
      harness.nextRange = null;

      await tester.tap(find.byKey(const Key('filter_chip_date')));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(container.read(logFilterProvider).fromDay, date(10));
      expect(container.read(logFilterProvider).toDay, date(11));
    });

    testWidgets('deleting the date chip clears only the range', (tester) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(tester);
      final ProviderContainer container = harness.container(tester);
      container.read(logFilterProvider.notifier)
        ..selectPlan(kBcsPlanId)
        ..setDateRange(date(10), date(11));
      await tester.pump();

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('filter_chip_date')),
          matching: find.byIcon(Icons.close),
        ),
      );
      await tester.pump();

      expect(container.read(logFilterProvider).hasDateRange, isFalse);
      expect(container.read(logFilterProvider).planId, kBcsPlanId);
      expect(chipLabel(tester, const Key('filter_chip_date')), 'Date');
    });

    testWidgets('the Log and Stats bars edit independent filters', (
      tester,
    ) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(tester);
      final ProviderContainer container = harness.container(tester);
      container.read(statsFilterProvider.notifier).selectPlan(kIeltsPlanId);
      await tester.pump();

      expect(chipSelected(tester, const Key('filter_chip_all')), isTrue);
      expect(chipLabel(tester, const Key('filter_chip_plan')), 'Plan');

      await tester.tap(find.byKey(const Key('filter_chip_all')));
      await tester.pump();
      expect(container.read(statsFilterProvider).planId, kIeltsPlanId);
    });

    testWidgets('the chip row survives a 2x text scale', (tester) async {
      final BarHarness harness = BarHarness(utc: utc);
      await harness.pump(tester, textScale: 2);

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('filter_chip_subject')), findsOneWidget);
    });
  });
}
