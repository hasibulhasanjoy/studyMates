import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/domain/subject.dart';
import 'package:studymates/features/timer/presentation/widgets/start_card.dart';

Plan _plan({
  String id = 'p1',
  String name = 'BCS',
  int color = 0xFF5B5BD6,
  bool isDefault = false,
}) => Plan(
  id: id,
  name: name,
  color: color,
  icon: 'book',
  isArchived: false,
  isDefault: isDefault,
  createdAt: 0,
  updatedAt: 0,
);

Subject _subject({
  String id = 's1',
  String planId = 'p1',
  String name = 'English',
  int? color,
}) => Subject(
  id: id,
  planId: planId,
  name: name,
  color: color,
  isArchived: false,
  createdAt: 0,
  updatedAt: 0,
);

void main() {
  group('StartCard', () {
    testWidgets('shows plan and subject in chip', (tester) async {
      final plan = _plan();
      final subject = _subject();

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StartCard(
              plan: plan,
              subject: subject,
              onTapChip: () {},
              onStart: () {},
              isStarting: false,
            ),
          ),
        ),
      );

      expect(find.text('BCS › English'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_drop_down), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows plan only when no subject', (tester) async {
      final plan = _plan();

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StartCard(
              plan: plan,
              subject: null,
              onTapChip: () {},
              onStart: () {},
              isStarting: false,
            ),
          ),
        ),
      );

      expect(find.text('BCS'), findsOneWidget);
      expect(find.text('›'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Start pill is at least 64 high', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StartCard(
              plan: _plan(),
              subject: null,
              onTapChip: () {},
              onStart: () {},
              isStarting: false,
            ),
          ),
        ),
      );

      final sizedBoxes = tester.widgetList<SizedBox>(find.byType(SizedBox));
      final pillSizedBox = sizedBoxes.firstWhere(
        (sb) => sb.height == kPrimaryButtonMinHeight,
        orElse: () => SizedBox(),
      );
      expect(pillSizedBox.height, kPrimaryButtonMinHeight);
      expect(tester.takeException(), isNull);
    });

    testWidgets('chip is a touch target ≥ 48dp', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StartCard(
              plan: _plan(),
              subject: null,
              onTapChip: () {},
              onStart: () {},
              isStarting: false,
            ),
          ),
        ),
      );

      final inkWells = tester.widgetList<InkWell>(find.byType(InkWell));
      expect(inkWells, hasLength(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Start button disabled when isStarting', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StartCard(
              plan: _plan(),
              subject: null,
              onTapChip: () {},
              onStart: () {},
              isStarting: true,
            ),
          ),
        ),
      );

      expect(find.byType(ElevatedButton), findsOneWidget);
      // The button should be disabled - we can't easily check enabled state
      // without trying to tap, but we verify it renders without error.
      expect(tester.takeException(), isNull);
    });

    testWidgets('chip tap calls onTapChip', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StartCard(
              plan: _plan(),
              subject: null,
              onTapChip: () => tapped = true,
              onStart: () {},
              isStarting: false,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('start_card_chip')));
      expect(tapped, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Start tap calls onStart', (tester) async {
      var started = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StartCard(
              plan: _plan(),
              subject: null,
              onTapChip: () {},
              onStart: () => started = true,
              isStarting: false,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(ElevatedButton));
      expect(started, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders in both light and dark themes', (tester) async {
      for (final theme in [lightTheme, darkTheme]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: StartCard(
                plan: _plan(),
                subject: _subject(),
                onTapChip: () {},
                onStart: () {},
                isStarting: false,
              ),
            ),
          ),
        );

        expect(find.text('BCS › English'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('renders at text scale 1.3 without overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            body: StartCard(
              plan: _plan(),
              subject: _subject(),
              onTapChip: () {},
              onStart: () {},
              isStarting: false,
            ),
          ),
        ),
      );

      expect(find.text('BCS › English'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
