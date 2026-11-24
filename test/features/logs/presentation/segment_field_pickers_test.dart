@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/logs/presentation/segment_field_pickers.dart';

Widget host(Future<void> Function(BuildContext) open) {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (BuildContext context) => TextButton(
          onPressed: () => open(context),
          child: const Text('open'),
        ),
      ),
    ),
  );
}

void main() {
  test('the providers resolve the real Material pickers', () {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(dateFieldPickerProvider), same(showDateFieldPicker));
    expect(container.read(timeFieldPickerProvider), same(showTimeFieldPicker));
  });

  testWidgets('the date picker returns the chosen day', (
    WidgetTester tester,
  ) async {
    DateTime? picked;
    await tester.pumpWidget(
      host((BuildContext context) async {
        picked = await showDateFieldPicker(context, DateTime(2026, 11, 10));
      }),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('12').last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(picked, DateTime(2026, 11, 12));
  });

  testWidgets('cancelling the date picker returns null', (
    WidgetTester tester,
  ) async {
    DateTime? picked = DateTime(2000);
    await tester.pumpWidget(
      host((BuildContext context) async {
        picked = await showDateFieldPicker(context, DateTime(2026, 11, 10));
      }),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
  });

  testWidgets('the time picker accepts typed input', (
    WidgetTester tester,
  ) async {
    TimeOfDay? picked;
    await tester.pumpWidget(
      host((BuildContext context) async {
        picked = await showTimeFieldPicker(
          context,
          const TimeOfDay(hour: 8, minute: 0),
        );
      }),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Switch to text input mode'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '9');
    await tester.enterText(find.byType(TextField).at(1), '30');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(picked, const TimeOfDay(hour: 9, minute: 30));
  });

  testWidgets('cancelling the time picker returns null', (
    WidgetTester tester,
  ) async {
    TimeOfDay? picked = const TimeOfDay(hour: 8, minute: 0);
    await tester.pumpWidget(
      host((BuildContext context) async {
        picked = await showTimeFieldPicker(
          context,
          const TimeOfDay(hour: 8, minute: 0),
        );
      }),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
  });
}
