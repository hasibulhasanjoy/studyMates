import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/core/theme/app_theme.dart';
import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/plans/domain/plan.dart';
import 'package:studymates/features/plans/presentation/providers/library_providers.dart';
import 'package:studymates/features/plans/presentation/widgets/plan_card.dart';

void main() {
  group('T-09 step 7: PlanCard', () {
    late Plan plan;
    late Plan archivedPlan;

    setUp(() {
      plan = Plan(
        id: 'plan-1',
        name: 'BCS',
        color: kSubjectIndigo.toARGB32(),
        icon: 'book',
        isArchived: false,
        isDefault: false,
        createdAt: 0,
        updatedAt: 0,
      );
      archivedPlan = plan.copyWith(name: 'History', isArchived: true);
    });

    testWidgets('shows the plan name and subject count text for 0, 1 and 3 '
        'subjects', (tester) async {
      const counts = [0, 1, 3];
      const labels = ['No subjects', '1 subject', '3 subjects'];
      for (var i = 0; i < counts.length; i++) {
        final count = counts[i];
        final label = labels[i];
        await tester.pumpWidget(
          _wrap(PlanCard(plan: plan, subjectCount: count)),
        );
        expect(
          find.text(label),
          findsOneWidget,
          reason: 'subject count $count should render as "$label"',
        );
        expect(find.text('BCS'), findsOneWidget);
      }
    });

    testWidgets('shows 0m from planTotalProvider and 2h 30m when overridden', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          key: const Key('total-zero'),
          overrides: [
            planTotalProvider.overrideWith((ref, id) => Duration.zero),
          ],
          child: MaterialApp(
            theme: lightTheme,
            home: Scaffold(body: PlanCard(plan: plan, subjectCount: 0)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('0m'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          key: const Key('total-2h30m'),
          overrides: [
            planTotalProvider.overrideWith(
              (ref, id) => const Duration(hours: 2, minutes: 30),
            ),
          ],
          child: MaterialApp(
            theme: lightTheme,
            home: Scaffold(body: PlanCard(plan: plan, subjectCount: 0)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2h 30m'), findsOneWidget);
      expect(find.text('0m'), findsNothing);
    });

    testWidgets('archived plan shows the Archived label and reduced opacity', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(PlanCard(plan: archivedPlan, subjectCount: 0)),
      );

      expect(find.text('Archived'), findsOneWidget);

      final opacity = tester.widget<Opacity>(find.byType(Opacity));
      expect(opacity.opacity, lessThan(1.0));
    });

    testWidgets('a normal plan does not show the Archived label', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(PlanCard(plan: plan, subjectCount: 0)));

      expect(find.text('Archived'), findsNothing);

      final opacity = tester.widget<Opacity>(find.byType(Opacity));
      expect(opacity.opacity, 1.0);
    });

    testWidgets(
      'tapping the card triggers navigation to the Plan Detail route',
      (tester) async {
        var tapped = false;
        await tester.pumpWidget(
          _wrap(
            PlanCard(plan: plan, subjectCount: 0, onTap: () => tapped = true),
          ),
        );

        await tester.tap(find.byType(PlanCard));
        await tester.pumpAndSettle();

        expect(tapped, isTrue);
      },
    );

    testWidgets('tapping the edit icon calls the edit callback', (
      tester,
    ) async {
      var edited = false;
      await tester.pumpWidget(
        _wrap(
          PlanCard(plan: plan, subjectCount: 0, onEdit: () => edited = true),
        ),
      );

      await tester.tap(find.byKey(const Key('plan_card_edit')));
      await tester.pumpAndSettle();

      expect(edited, isTrue);
    });

    testWidgets('the card and edit button are at least 48 high', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(PlanCard(plan: plan, subjectCount: 0)));

      final cardBox = tester.renderObject<RenderBox>(find.byType(PlanCard));
      expect(
        cardBox.size.height,
        greaterThanOrEqualTo(kMinTouchTarget),
        reason:
            'the card must be at least 48dp high so it is a valid tap target',
      );

      final editBox = tester.renderObject<RenderBox>(
        find.byKey(const Key('plan_card_edit')),
      );
      expect(
        editBox.size.height,
        greaterThanOrEqualTo(kMinTouchTarget),
        reason: 'the edit button must be at least 48dp high',
      );
      expect(
        editBox.size.width,
        greaterThanOrEqualTo(kMinTouchTarget),
        reason: 'the edit button must be at least 48dp wide',
      );
    });

    testWidgets('a 40-character name including Bangla text does not overflow', (
      tester,
    ) async {
      // 40 code points: 30 Latin chars + 10 Bengali digits (০-৯).
      const banglaDigits = '০১২৩৪৫৬৭৮৯';
      final longName = 'A' * 30 + banglaDigits;
      expect(longName.runes.length, 40);

      final longPlan = plan.copyWith(name: longName);

      await tester.pumpWidget(_wrap(PlanCard(plan: longPlan, subjectCount: 1)));
      // pumpWidget throws a FlutterError on overflow; reaching here means
      // the ellipsis rendered without an exception.
      expect(tester.takeException(), isNull);
      expect(find.text(longName), findsOneWidget);
    });
  });
}

/// Wraps a [PlanCard] in a [ProviderScope] and the app theme so the card
/// renders with the design tokens (radius 20, surface color, text styles).
Widget _wrap(Widget child) => ProviderScope(
  child: MaterialApp(
    theme: lightTheme,
    home: Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: child,
        ),
      ),
    ),
  ),
);
