@Timeout(Duration(seconds: 30))
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/settings/data/csv_file_writer.dart';
import 'package:studymates/features/settings/domain/csv_encoder.dart';

void main() {
  late Directory tempDir;
  late TempDirCsvFileWriter writer;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('studymates_export_test_');
    writer = TempDirCsvFileWriter(directoryProvider: () async => tempDir);
  });

  tearDown(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  test('writes the exact bytes and returns an existing absolute path', () async {
    final List<int> bytes = <int>[0xEF, 0xBB, 0xBF, 0x41, 0x42];

    final String path = await writer.write(
      'studymates_export_20261110_080000.csv',
      bytes,
    );

    final File file = File(path);
    expect(file.existsSync(), isTrue);
    expect(file.parent.absolute.path, tempDir.absolute.path);
    expect(await file.readAsBytes(), bytes);
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('the written file starts with the UTF-8 BOM', () async {
    final String path = await writer.write(
      'studymates_export_20261110_080000.csv',
      CsvEncoder.toExcelBytes('name,গণিত\r\n'),
    );

    final List<int> bytes = await File(path).readAsBytes();
    expect(bytes.take(3).toList(), <int>[0xEF, 0xBB, 0xBF]);
    expect(utf8.decode(bytes.sublist(3)), 'name,গণিত\r\n');
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('deletes older exports and keeps unrelated files', () async {
    final File old = File(
      '${tempDir.path}${Platform.pathSeparator}studymates_export_20250101_000000.csv',
    )..writeAsStringSync('old');
    final File unrelated = File(
      '${tempDir.path}${Platform.pathSeparator}notes.csv',
    )..writeAsStringSync('keep');
    final File otherExtension = File(
      '${tempDir.path}${Platform.pathSeparator}studymates_export_notes.txt',
    )..writeAsStringSync('keep');

    await writer.write(
      'studymates_export_20261110_080000.csv',
      <int>[1, 2, 3],
    );

    expect(old.existsSync(), isFalse);
    expect(unrelated.existsSync(), isTrue);
    expect(otherExtension.existsSync(), isTrue);
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('a second export replaces the previous export file', () async {
    final String firstPath = await writer.write(
      'studymates_export_20261110_080000.csv',
      <int>[1],
    );
    final String secondPath = await writer.write(
      'studymates_export_20261110_090000.csv',
      <int>[2],
    );

    expect(File(firstPath).existsSync(), isFalse);
    expect(File(secondPath).existsSync(), isTrue);
    expect(await File(secondPath).readAsBytes(), <int>[2]);
  }, timeout: const Timeout(Duration(seconds: 10)));
}
