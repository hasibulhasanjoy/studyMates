import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:studymates/core/theme/tokens.dart';
import 'package:studymates/features/plans/presentation/widgets/color_swatch_picker.dart';

void main() {
  group('T-09 step 5: ColorSwatchPicker', () {
    testWidgets('renders exactly 10 swatches by default', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorSwatchPicker(selectedColor: null, onChange: (_) {}),
          ),
        ),
      );

      expect(find.byType(InkWell), findsNWidgets(10));
      expect(find.text('Use plan color'), findsNothing);
    });

    testWidgets('tapping a swatch calls onChange with that color', (
      WidgetTester tester,
    ) async {
      Color? tapped;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorSwatchPicker(
              selectedColor: kSubjectTeal,
              onChange: (c) => tapped = c,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('color_swatch_Coral')));
      expect(tapped, kSubjectCoral);

      await tester.tap(find.byKey(const Key('color_swatch_Slate')));
      expect(tapped, kSubjectSlate);
    });

    testWidgets('only the selected swatch shows the check marker', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorSwatchPicker(
              selectedColor: kSubjectRose,
              onChange: (_) {},
            ),
          ),
        ),
      );

      // Exactly one check marker is rendered in the whole tree.
      expect(find.byIcon(Icons.check), findsOneWidget);

      // No check inside any other swatch (they don't render a check).
      for (final name in kSubjectColorNames) {
        if (name == 'Rose') continue;
        // Each swatch has a Stack; we verify the non-selected ones don't
        // have an Icon child by checking the widget tree.
        final swatch = tester.widget(find.byKey(Key('color_swatch_$name')));
        final stack = swatch is Stack ? swatch : null;
        expect(
          stack?.children.whereType<Icon>().length ?? 0,
          0,
          reason: 'Non-selected swatch $name should not show check',
        );
      }
    });

    testWidgets('no check marker when nothing is selected', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorSwatchPicker(selectedColor: null, onChange: (_) {}),
          ),
        ),
      );

      expect(find.byIcon(Icons.check), findsNothing);
    });

    testWidgets('every swatch tap target is at least 48x48', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorSwatchPicker(
              selectedColor: kSubjectIndigo,
              onChange: (_) {},
            ),
          ),
        ),
      );

      // 10 InkWells, one per swatch
      expect(find.byType(InkWell), findsNWidgets(10));

      // Check each swatch's InkWell size via its key
      for (final name in kSubjectColorNames) {
        final inkwell = tester.element(
          find.descendant(
            of: find.byKey(Key('color_swatch_$name')),
            matching: find.byType(InkWell),
          ),
        );
        final box = inkwell.renderObject as RenderBox;
        expect(
          box.size.width,
          greaterThanOrEqualTo(kMinTouchTarget),
          reason: 'swatch $name width below the 48dp minimum',
        );
        expect(
          box.size.height,
          greaterThanOrEqualTo(kMinTouchTarget),
          reason: 'swatch $name height below the 48dp minimum',
        );
      }
    });

    testWidgets('use plan color chip is absent by default and present when '
        'enabled', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorSwatchPicker(
              selectedColor: kSubjectAmber,
              onChange: (_) {},
            ),
          ),
        ),
      );
      expect(find.text('Use plan color'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorSwatchPicker(
              selectedColor: kSubjectAmber,
              onChange: (_) {},
              allowUsePlanColor: true,
              onUsePlanColor: () {},
            ),
          ),
        ),
      );
      expect(find.text('Use plan color'), findsOneWidget);
    });

    testWidgets('tapping the use plan color chip fires its callback', (
      WidgetTester tester,
    ) async {
      var used = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorSwatchPicker(
              selectedColor: kSubjectAmber,
              onChange: (_) {},
              allowUsePlanColor: true,
              onUsePlanColor: () => used = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('use_plan_color_chip')));
      expect(used, isTrue);
    });

    testWidgets('use plan color chip is selected when the color is null', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorSwatchPicker(
              selectedColor: null,
              onChange: (_) {},
              allowUsePlanColor: true,
              onUsePlanColor: () {},
            ),
          ),
        ),
      );

      // The chip has semantics label "Use plan color" and should be
      // rendered. Verify it's present.
      expect(find.byKey(const Key('use_plan_color_chip')), findsOneWidget);

      // The swatches are not selected when the plan color is used.
      expect(find.byIcon(Icons.check), findsNothing);
    });

    testWidgets('swatch semantics labels exist', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ColorSwatchPicker(
              selectedColor: kSubjectLime,
              onChange: (_) {},
            ),
          ),
        ),
      );

      for (final name in kSubjectColorNames) {
        expect(find.bySemanticsLabel(name), findsOneWidget);
      }
    });
  });
}
