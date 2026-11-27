@Timeout(Duration(seconds: 30))
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:studymates/features/settings/data/csv_export_service.dart';
import 'package:studymates/features/settings/data/csv_file_writer.dart';
import 'package:studymates/features/settings/data/csv_sharer.dart';
import 'package:studymates/features/settings/domain/log_export_builder.dart';
import 'package:studymates/features/settings/domain/log_export_item.dart';
import 'package:studymates/features/settings/domain/log_export_repository.dart';
import 'package:studymates/features/timer/domain/segment.dart';
import 'package:studymates/features/timer/domain/session.dart';

const int minute = 60000;
const String exportPath = '/tmp/studymates_export_20261110_080500.csv';

/// Local 2026-11-10 08:05:00 with a fixed +6 offset.
int at(int year, int month, int day, int hour, int minuteOfHour) =>
    DateTime.utc(year, month, day, hour - 6, minuteOfHour)
        .millisecondsSinceEpoch;

DateTime toLocal(int ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).add(
      const Duration(hours: 6),
    );

LogExportItem completedItem(
  String id, {
  required int start,
  String plan = 'BCS',
}) {
  final int end = start + 60 * minute;
  return LogExportItem(
    session: Session(
      id: id,
      planId: 'p1',
      subjectId: 's1',
      startedAt: start,
      endedAt: end,
      status: SessionStatus.completed,
      source: SessionSource.timer,
      note: null,
      needsReview: false,
      createdAt: 0,
      updatedAt: 0,
      segments: <Segment>[
        Segment(id: '$id-seg', startAt: start, endAt: end),
      ],
    ),
    planName: plan,
    subjectName: 'English',
  );
}

class _MockRepository extends Mock implements LogExportRepository {}

class _MockWriter extends Mock implements CsvFileWriter {}

class _MockSharer extends Mock implements CsvSharer {}

List<String> dataRows(List<int> bytes) {
  final List<String> rows = utf8.decode(bytes.sublist(3)).split('\r\n');
  rows.removeLast();
  return rows.sublist(1);
}

void main() {
  late _MockRepository repository;
  late _MockWriter writer;
  late _MockSharer sharer;
  late CsvExportService service;

  setUp(() {
    repository = _MockRepository();
    writer = _MockWriter();
    sharer = _MockSharer();

    when(() => repository.loadAllCompleted()).thenAnswer(
      (_) async => <LogExportItem>[],
    );
    when(() => writer.write(any(), any())).thenAnswer(
      (_) async => exportPath,
    );
    when(() => sharer.shareFile(any())).thenAnswer((_) async {});

    service = CsvExportService(
      repository: repository,
      fileWriter: writer,
      sharer: sharer,
      toLocal: toLocal,
      clock: () => at(2026, 11, 10, 8, 5),
    );
  });

  test('no completed sessions writes and shares nothing', () async {
    final CsvExportResult result = await service.export();

    expect(result, const CsvExportNothingToExport());
    verify(() => repository.loadAllCompleted()).called(1);
    verifyNever(() => writer.write(any(), any()));
    verifyNever(() => sharer.shareFile(any()));
  });

  test('one session produces the expected file, bytes and result', () async {
    when(() => repository.loadAllCompleted()).thenAnswer(
      (_) async => <LogExportItem>[
        completedItem('c1', start: at(2026, 11, 10, 8, 0)),
      ],
    );

    final CsvExportResult result = await service.export();

    expect(result, const CsvExportSuccess(1));

    final List<dynamic> captured = verify(
      () => writer.write(captureAny(), captureAny()),
    ).captured;
    expect(captured[0], 'studymates_export_20261110_080500.csv');

    final List<int> bytes = captured[1] as List<int>;
    expect(bytes.take(3).toList(), <int>[0xEF, 0xBB, 0xBF]);
    final String csv = utf8.decode(bytes.sublist(3));
    expect(csv.split('\r\n').first.split(','), LogExportBuilder.exportHeader);
    expect(
      dataRows(bytes),
      <String>[
        'c1,BCS,English,2026-11-10T08:00:00,2026-11-10T09:00:00,'
            '60.00,0.00,,TIMER',
      ],
    );
    verify(() => sharer.shareFile(exportPath)).called(1);
  });

  test('two sessions export two rows and report the count', () async {
    when(() => repository.loadAllCompleted()).thenAnswer(
      (_) async => <LogExportItem>[
        completedItem('c1', start: at(2026, 11, 10, 8, 0)),
        completedItem('c2', start: at(2026, 11, 11, 8, 0)),
      ],
    );

    final CsvExportResult result = await service.export();

    expect(result, const CsvExportSuccess(2));
    final List<dynamic> captured = verify(
      () => writer.write(captureAny(), captureAny()),
    ).captured;
    expect(dataRows(captured[1] as List<int>), hasLength(2));
    verify(() => sharer.shareFile(exportPath)).called(1);
  });

  test('counts only completed rows even if the repository returns more', () async {
    final LogExportItem completed = completedItem(
      'c1',
      start: at(2026, 11, 10, 8, 0),
    );
    final LogExportItem running = LogExportItem(
      session: Session(
        id: 'r1',
        planId: 'p1',
        subjectId: null,
        startedAt: at(2026, 11, 10, 9, 0),
        endedAt: null,
        status: SessionStatus.running,
        source: SessionSource.timer,
        note: null,
        needsReview: false,
        createdAt: 0,
        updatedAt: 0,
        segments: <Segment>[
          Segment(
            id: 'r1-seg',
            startAt: at(2026, 11, 10, 9, 0),
            endAt: null,
          ),
        ],
      ),
      planName: 'BCS',
      subjectName: null,
    );
    when(() => repository.loadAllCompleted()).thenAnswer(
      (_) async => <LogExportItem>[completed, running],
    );

    expect(await service.export(), const CsvExportSuccess(1));
  });

  test('a write failure becomes CsvExportFailure and skips sharing', () async {
    when(() => repository.loadAllCompleted()).thenAnswer(
      (_) async => <LogExportItem>[
        completedItem('c1', start: at(2026, 11, 10, 8, 0)),
      ],
    );
    when(() => writer.write(any(), any())).thenThrow(
      const FileSystemException('disk full'),
    );

    expect(await service.export(), const CsvExportFailure());
    verifyNever(() => sharer.shareFile(any()));
  });

  test('a read failure becomes CsvExportFailure and skips writing', () async {
    when(() => repository.loadAllCompleted()).thenThrow(StateError('db'));

    expect(await service.export(), const CsvExportFailure());
    verifyNever(() => writer.write(any(), any()));
    verifyNever(() => sharer.shareFile(any()));
  });

  test('a share failure becomes CsvExportFailure', () async {
    when(() => repository.loadAllCompleted()).thenAnswer(
      (_) async => <LogExportItem>[
        completedItem('c1', start: at(2026, 11, 10, 8, 0)),
      ],
    );
    when(() => sharer.shareFile(any())).thenThrow(
      StateError('no share sheet'),
    );

    expect(await service.export(), const CsvExportFailure());
  });

  test('a dismissed share sheet is not a failure', () async {
    when(() => repository.loadAllCompleted()).thenAnswer(
      (_) async => <LogExportItem>[
        completedItem('c1', start: at(2026, 11, 10, 8, 0)),
      ],
    );
    when(() => sharer.shareFile(any())).thenAnswer((_) async {});

    expect(await service.export(), const CsvExportSuccess(1));
  });
}
