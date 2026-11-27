@Timeout(Duration(seconds: 30))
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/features/settings/data/csv_export_service.dart';
import 'package:studymates/features/settings/presentation/csv_export_controller.dart';
import 'package:studymates/features/settings/presentation/csv_export_providers.dart';

class _MockExporter extends Mock implements CsvExporter {}

void main() {
  late _MockExporter exporter;
  late ProviderContainer container;
  late CsvExportController controller;

  setUp(() {
    exporter = _MockExporter();
    container = ProviderContainer(
      overrides: [
        csvExportServiceProvider.overrideWithValue(exporter),
      ],
    );
    controller = container.read(csvExportControllerProvider.notifier);
  });

  tearDown(() => container.dispose());

  CsvExportState state() => container.read(csvExportControllerProvider);

  test('starts idle', () {
    expect(state(), const CsvExportState.idle());
    expect(state().isExporting, isFalse);
    expect(state().result, isNull);
    expect(state().resultToken, 0);
  });

  test('marks the export busy until the service completes', () async {
    final Completer<CsvExportResult> completer =
        Completer<CsvExportResult>();
    when(() => exporter.export()).thenAnswer((_) => completer.future);

    final Future<void> pending = controller.export();

    expect(state().isExporting, isTrue);
    expect(state().result, isNull);

    completer.complete(const CsvExportSuccess(2));
    await pending;

    expect(state().isExporting, isFalse);
    expect(state().result, const CsvExportSuccess(2));
    expect(state().resultToken, 1);
    verify(() => exporter.export()).called(1);
  });

  test('a second call while busy is ignored', () async {
    final Completer<CsvExportResult> completer =
        Completer<CsvExportResult>();
    when(() => exporter.export()).thenAnswer((_) => completer.future);

    final Future<void> first = controller.export();
    final Future<void> second = controller.export();

    expect(state().isExporting, isTrue);
    completer.complete(const CsvExportSuccess(1));
    await Future.wait(<Future<void>>[first, second]);

    verify(() => exporter.export()).called(1);
    expect(state().result, const CsvExportSuccess(1));
  });

  test('a throwing service becomes CsvExportFailure', () async {
    when(() => exporter.export()).thenThrow(StateError('boom'));

    await controller.export();

    expect(state().isExporting, isFalse);
    expect(state().result, const CsvExportFailure());
    expect(state().resultToken, 1);
  });

  test('repeated equal results still bump the token', () async {
    when(() => exporter.export()).thenAnswer(
      (_) async => const CsvExportNothingToExport(),
    );

    await controller.export();
    expect(state().result, const CsvExportNothingToExport());
    expect(state().resultToken, 1);

    await controller.export();
    expect(state().result, const CsvExportNothingToExport());
    expect(state().resultToken, 2);
    verify(() => exporter.export()).called(2);
  });
}
