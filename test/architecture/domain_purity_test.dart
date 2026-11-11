import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Matches an import or export directive that targets `package:flutter/` or
/// `dart:ui`, with single or double quotes and flexible whitespace. Anchored
/// to the start of the line so comments never match.
final RegExp _forbiddenDirective = RegExp(
  r'''^\s*(?:import|export)\s+(['"])(?:package:flutter/|dart:ui)''',
);

/// Returns every `lib/**/domain/` directory that exists.
List<Directory> _domainDirectories(Directory lib) {
  if (!lib.existsSync()) {
    return <Directory>[];
  }
  return lib
      .listSync(recursive: true, followLinks: false)
      .whereType<Directory>()
      .where(
        (Directory d) =>
            d.uri.pathSegments.where((String s) => s.isNotEmpty).last ==
            'domain',
      )
      .toList();
}

void main() {
  test('domain layer never imports Flutter (package:flutter/ or dart:ui)', () {
    final List<String> offenders = <String>[];

    for (final Directory domain in _domainDirectories(Directory('lib'))) {
      final Iterable<File> dartFiles = domain
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'));

      for (final File file in dartFiles) {
        final List<String> lines = file.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          if (_forbiddenDirective.hasMatch(lines[i])) {
            final String path = file.path.replaceAll(r'\', '/');
            offenders.add('$path:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Domain files must not import Flutter. Offending lines:\n'
          '${offenders.join('\n')}',
    );
  });
}
