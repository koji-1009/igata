// A package the generated code is written into, analyzed and run there as a
// user's code is.
import 'dart:convert';
import 'dart:io';

import 'package:cli_util/cli_util.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// The analysis options of the package: the recommended lints and strict
/// analysis.
const analysisOptions = '''
include: package:lints/recommended.yaml
analyzer:
  language:
    strict-casts: true
    strict-inference: true
    strict-raw-types: true
''';

/// A diagnostic `dart analyze --format=machine` reports.
typedef Reported = ({String file, int line, String code, String text});

/// A new package in a temporary directory, of [pubspec] and
/// [analysisOptions].
Directory tempPackage(String prefix, String pubspec) {
  // Resolved as the analyzer reports paths (macOS: /var is /private/var).
  final package = Directory(
    Directory.systemTemp.createTempSync(prefix).resolveSymbolicLinksSync(),
  );
  write(package, 'pubspec.yaml', pubspec);
  write(package, 'analysis_options.yaml', analysisOptions);
  return package;
}

/// A copy of the package test_fixtures/[name] (its pubspec.yaml,
/// pubspec.lock and analysis_options.yaml) in a temporary directory.
Directory fixturePackage(String name) {
  final package = Directory(
    Directory.systemTemp
        .createTempSync('igata_${name}_')
        .resolveSymbolicLinksSync(),
  );
  for (final file in [
    'pubspec.yaml',
    'pubspec.lock',
    'analysis_options.yaml',
  ]) {
    File(p.join('test_fixtures', name, file))
        .copySync(p.join(package.path, file));
  }
  return package;
}

/// Writes [text] to [path] under [package].
void write(Directory package, String path, String text) {
  File(p.join(package.path, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
}

/// Writes [files], generated, to [dir] under [package], without the line
/// that ignores the lints.
void writeGenerated(Directory package, String dir, Map<String, String> files) {
  for (final MapEntry(:key, :value) in files.entries) {
    write(
      package,
      '$dir/$key',
      value.replaceFirst('// ignore_for_file: type=lint\n', ''),
    );
  }
}

/// Runs `dart` with [args] in [dir]; fails the test where it fails.
void run(List<String> args, String dir) {
  final result = Process.runSync(dartExecutable!, args, workingDirectory: dir);
  if (result.exitCode != 0) {
    fail('dart ${args.join(' ')}: ${result.stdout}${result.stderr}');
  }
}

/// The diagnostics `dart analyze` reports for the package at [dir].
List<Reported> analyze(String dir) {
  final result = Process.runSync(dartExecutable!, [
    'analyze',
    '--format=machine',
    '--fatal-infos',
    '.',
  ], workingDirectory: dir);
  return [
    for (final line in LineSplitter.split('${result.stdout}${result.stderr}'))
      if (line.split('|') case [
        _,
        _,
        final code,
        final file,
        final at,
        _,
        _,
        ...,
      ])
        (
          file: p.normalize(p.absolute(dir, file)),
          line: int.parse(at),
          code: code.toLowerCase(),
          text: line,
        ),
  ];
}

/// The diagnostics of [reported] in [path] of the package.
List<Reported> reportedIn(List<Reported> reported, String path) => [
  for (final r in reported)
    if (r.file.endsWith(p.joinAll(path.split('/')))) r,
];

/// [reported], one per line as `path:line: code: message`, the path
/// relative to [package].
String shown(Directory package, Iterable<Reported> reported) => reported
    .map(
      (r) =>
          '${p.relative(r.file, from: package.path)}:${r.line}: ${r.code}: '
          '${r.text.split('|').skip(7).join('|')}\n',
    )
    .join();
