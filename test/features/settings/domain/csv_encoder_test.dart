@Timeout(Duration(seconds: 30))
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studymates/features/settings/domain/csv_encoder.dart';

void main() {
  group('escapeField', () {
    test('leaves plain text unchanged', () {
      expect(CsvEncoder.escapeField('BCS'), 'BCS');
    });

    test('turns null into an empty field', () {
      expect(CsvEncoder.escapeField(null), '');
    });

    test('turns an empty string into an empty field', () {
      expect(CsvEncoder.escapeField(''), '');
    });

    test('quotes a field containing a comma', () {
      expect(CsvEncoder.escapeField('a,b'), '"a,b"');
    });

    test('doubles embedded double quotes', () {
      expect(CsvEncoder.escapeField('say "hi"'), '"say ""hi"""');
    });

    test('quotes and preserves LF, CR and CRLF', () {
      expect(CsvEncoder.escapeField('line1\nline2'), '"line1\nline2"');
      expect(CsvEncoder.escapeField('line1\rline2'), '"line1\rline2"');
      expect(CsvEncoder.escapeField('line1\r\nline2'), '"line1\r\nline2"');
    });

    test('leaves Bangla text unchanged and unquoted', () {
      expect(CsvEncoder.escapeField('গণিত'), 'গণিত');
    });

    test('quotes a field that mixes a comma and a quote', () {
      expect(CsvEncoder.escapeField('Read "Ch 3", now'),
          '"Read ""Ch 3"", now"');
    });
  });

  group('encodeRow', () {
    test('joins escaped fields with commas', () {
      expect(CsvEncoder.encodeRow(<String?>['a', 'b', 'c']), 'a,b,c');
    });

    test('keeps empty fields in place', () {
      expect(CsvEncoder.encodeRow(<String?>['a', null, 'c']), 'a,,c');
    });

    test('escapes each field independently', () {
      expect(
        CsvEncoder.encodeRow(<String?>['a,b', 'say "hi"', '']),
        '"a,b","say ""hi""",',
      );
    });
  });

  group('encodeDocument', () {
    test('ends every row, including the last, with CRLF', () {
      final String text = CsvEncoder.encodeDocument(
        <String>['a', 'b'],
        <List<String?>>[
          <String?>['1', '2'],
          <String?>['3', '4'],
        ],
      );

      expect(text, 'a,b\r\n1,2\r\n3,4\r\n');
      expect(text.split('\r\n').last, isEmpty);
    });

    test('returns the header row alone when there are no rows', () {
      expect(
        CsvEncoder.encodeDocument(<String>['a', 'b'], <List<String?>>[]),
        'a,b\r\n',
      );
    });

    test('keeps line breaks inside a quoted note exactly as typed', () {
      final String text = CsvEncoder.encodeDocument(
        <String>['note'],
        <List<String?>>[
          <String?>['first\nsecond'],
        ],
      );

      expect(text, 'note\r\n"first\nsecond"\r\n');
    });
  });

  group('toExcelBytes', () {
    test('starts with the UTF-8 BOM and decodes back to the text', () {
      final List<int> bytes = CsvEncoder.toExcelBytes('a,b\r\nগণিত,১\r\n');

      expect(bytes.take(3).toList(), <int>[0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.sublist(3)), 'a,b\r\nগণিত,১\r\n');
      expect(CsvEncoder.excelBom, <int>[0xEF, 0xBB, 0xBF]);
    });

    test('adds exactly one BOM', () {
      final List<int> bytes = CsvEncoder.toExcelBytes('x');
      expect(bytes, <int>[0xEF, 0xBB, 0xBF, 0x78]);
    });
  });
}
