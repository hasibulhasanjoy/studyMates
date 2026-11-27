@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/features/settings/data/csv_export_service.dart';
import 'package:studymates/features/settings/presentation/csv_export_providers.dart';
import 'package:studymates/features/settings/presentation/widgets/export_csv_tile.dart';

class _MockExporter extends Mock implements CsvExporter {}

void main() {
  late _MockExporter exporter;

  setUp(() {
    exporter = _MockExporter();
  });

  Future<void> pumpTile(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          csvExportServiceProvider.overrideWithValue(exporter),
        ],
        child: const MaterialApp(home: Scaffold(body: ExportCsvTile())),
      ),
    );
  }

  testWidgets('renders the icon, exact title and subtitle', (
    WidgetTester tester,
  ) async {
    await pumpTile(tester);

    expect(find.byKey(const Key('export_csv_tile')), findsOneWidget);
    expect(find.byIcon(Symbols.file_download_rounded), findsOneWidget);
    expect(find.text('Export all logs (CSV)'), findsOneWidget);
    expect(
      find.text('Share your study logs as a spreadsheet file.'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a successful export is silent', (WidgetTester tester) async {
    when(() => exporter.export()).thenAnswer(
      (_) async => const CsvExportSuccess(2),
    );

    await pumpTile(tester);
    await tester.tap(find.text('Export all logs (CSV)'));
    await tester.pump();
    await tester.pump();

    verify(() => exporter.export()).called(1);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('an empty export shows the exact message', (
    WidgetTester tester,
  ) async {
    when(() => exporter.export()).thenAnswer(
      (_) async => const CsvExportNothingToExport(),
    );

    await pumpTile(tester);
    await tester.tap(find.text('Export all logs (CSV)'));
    await tester.pump();
    await tester.pump();

    expect(
      find.text('Nothing to export yet. Finish a study session first.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('a failed export shows the exact message', (
    WidgetTester tester,
  ) async {
    when(() => exporter.export()).thenThrow(StateError('boom'));

    await pumpTile(tester);
    await tester.tap(find.text('Export all logs (CSV)'));
    await tester.pump();
    await tester.pump();

    expect(
      find.text("Couldn't export your logs. Please try again."),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('while busy the row is disabled and a second tap is ignored', (
    WidgetTester tester,
  ) async {
    final Completer<CsvExportResult> completer =
        Completer<CsvExportResult>();
    when(() => exporter.export()).thenAnswer((_) => completer.future);

    await pumpTile(tester);
    await tester.tap(find.text('Export all logs (CSV)'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final ListTile tile = tester.widget<ListTile>(
      find.byKey(const Key('export_csv_tile')),
    );
    expect(tile.enabled, isFalse);
    expect(tile.onTap, isNull);

    await tester.tap(find.text('Export all logs (CSV)'), warnIfMissed: false);
    await tester.pump();
    verify(() => exporter.export()).called(1);

    completer.complete(const CsvExportSuccess(1));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
