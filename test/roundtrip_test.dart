// Runtime behaviour: the generated code run as a user's code runs it.
//
// test/roundtrip/<name>/: input.json is generated with each serializer into
// test/<name>/ of a package, next to roundtrip.dart as roundtrip_test.dart,
// which `dart test` runs there: every test passes, and the package has no
// diagnostics. The runtime is the package's lib/client.dart.
//
// plain: test_fixtures/roundtrip_e2e, a package that depends on igata by its
// path, with the recommended lints and strict analysis, whose lib/client.dart
// exports the runtime itself; its tests write their line and branch coverage
// of igata to coverage/runtime, the runtime's. (Not a member of a workspace
// of igata's: pub then requires the member in igata's published package,
// which leaves test_fixtures/ out.) freezed: a copy of
// test_fixtures/freezed_e2e, where build_runner builds the library's code
// before. equatable: a copy of test_fixtures/equatable_e2e. In both, the
// runtime is its copy, and test/spec/<name>/ is generated too, with that
// serializer and its other options, into lib/spec/<name>/ without the line
// that ignores the lints.
@Tags(['roundtrip'])
@Timeout(Duration(minutes: 10))
library;

import 'dart:convert';
import 'dart:io';

import 'package:cli_util/cli_util.dart';
import 'package:igata/igata.dart';
import 'package:igata/src/templates/templates.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/cases.dart' as spec;
import 'support/package.dart';

/// The name of the plain package.
const roundtripPackage = 'igata_roundtrip_e2e';

/// The name of the package of [serializer].
String packageName(Serializer serializer) => switch (serializer) {
  Serializer.plain => roundtripPackage,
  Serializer.freezed => 'igata_freezed_e2e',
  Serializer.equatable => 'igata_equatable_e2e',
};

/// A test `dart test` ran: its name, and the errors it reported.
typedef Ran = ({String name, List<String> errors});

void main() {
  final cases = [
    for (final dir in Directory(p.join('test', 'roundtrip')).listSync())
      if (dir is Directory) p.basename(dir.path),
  ]..sort();

  for (final serializer in Serializer.values) {
    group(serializer.cliName, () {
      late Directory package;
      late Map<String, List<Ran>> ran;
      late List<Reported> reported;

      setUpAll(() {
        package = switch (serializer) {
          Serializer.plain => plainPackage(),
          Serializer.freezed => fixturePackage('freezed_e2e'),
          Serializer.equatable => fixturePackage('equatable_e2e'),
        };
        if (serializer != Serializer.plain) {
          write(package, p.join('lib', 'client.dart'), clientTemplate);
        }
        for (final name in cases) {
          final dir = p.join('test', 'roundtrip', name);
          final input = File(p.join(dir, 'input.json'));
          final result = generate(
            input.readAsStringSync(),
            url: p.toUri(input.absolute.path),
            options: GenerateOptions(
              serializer: serializer,
              client: 'package:${packageName(serializer)}/client.dart',
              version: 'test',
            ),
          );
          for (final MapEntry(:key, :value) in result.files.entries) {
            write(package, p.join('test', name, key), value);
          }
          write(
            package,
            p.join('test', name, 'roundtrip_test.dart'),
            File(p.join(dir, 'roundtrip.dart')).readAsStringSync(),
          );
        }
        if (serializer != Serializer.plain) {
          for (final dir in spec.cases('spec')) {
            final (input, text) = spec.readInput(dir);
            final options = spec.readOptions(dir);
            final result = generate(
              text,
              url: p.toUri(p.join(dir, input)),
              read: (url) => File.fromUri(url).readAsStringSync(),
              options: GenerateOptions(
                serializer: serializer,
                name: options.name,
                client: '../../client.dart',
                looseNullable: options.looseNullable,
                binaryFormat: options.binaryFormat,
                onlyUsed: options.onlyUsed,
                version: options.version,
              ),
            );
            writeGenerated(
              package,
              p.join('lib', 'spec', p.basename(dir)),
              result.files,
            );
          }
        }
        run(['pub', 'get'], package.path);
        if (serializer == Serializer.freezed) {
          run(['run', 'build_runner', 'build'], package.path);
        }
        ran = runTests(
          package.path,
          coverage: serializer == Serializer.plain ? runtimeCoverage() : null,
        );
        reported = analyze(package.path);
      });

      tearDownAll(
        () => serializer == Serializer.plain
            ? Directory(p.join(package.path, 'test'))
                  .deleteSync(recursive: true)
            : package.deleteSync(recursive: true),
      );

      for (final name in cases) {
        test('$name: every test passes', () {
          final tests =
              ran[p.join('test', name, 'roundtrip_test.dart')] ?? const <Ran>[];
          expect(tests, isNotEmpty);
          expect([
            for (final t in tests)
              if (t.errors.isNotEmpty) '${t.name}\n${t.errors.join('\n')}',
          ], isEmpty);
        });
      }

      test('the package has no diagnostics', () {
        expect(shown(package, reported), '');
      });
    });
  }
}

/// The plain package, test_fixtures/roundtrip_e2e, without the tests an
/// earlier run left.
Directory plainPackage() {
  final package = Directory(p.absolute('test_fixtures', 'roundtrip_e2e'))
      .resolveSymbolicLinksSync();
  final tests = Directory(p.join(package, 'test'));
  if (tests.existsSync()) tests.deleteSync(recursive: true);
  return Directory(package);
}

/// coverage/runtime, emptied: where the plain package's tests write their
/// coverage of igata.
String runtimeCoverage() {
  final dir = Directory(p.absolute('coverage', 'runtime'));
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  return dir.path;
}

/// The tests `dart test` runs in the package at [dir], by the path of their
/// file in it; with their line and branch coverage of igata written to the
/// directory [coverage] as package:coverage's JSON, where given.
Map<String, List<Ran>> runTests(String dir, {String? coverage}) {
  final result = Process.runSync(dartExecutable!, [
    'test',
    '--reporter',
    'json',
    if (coverage != null) ...[
      '--coverage=$coverage',
      '--branch-coverage',
      r'--coverage-package=^igata$',
    ],
  ], workingDirectory: dir);
  final suites = <int, String>{};
  final started = <int, ({String suite, String name, List<String> errors})>{};
  final ran = <String, List<Ran>>{};
  for (final line in LineSplitter.split('${result.stdout}')) {
    if (!line.startsWith('{')) continue;
    final event = jsonDecode(line) as Map<String, Object?>;
    switch (event['type']) {
      case 'suite':
        final suite = event['suite'] as Map<String, Object?>;
        suites[suite['id'] as int] = suite['path'] as String;
      case 'testStart':
        final test = event['test'] as Map<String, Object?>;
        started[test['id'] as int] = (
          suite: suites[test['suiteID'] as int]!,
          name: test['name'] as String,
          errors: <String>[],
        );
      case 'error':
        started[event['testID'] as int]!.errors.add(
          '${event['error']}\n${event['stackTrace']}',
        );
      case 'testDone':
        final test = started[event['testID'] as int]!;
        // Loading a file is a test of its own, hidden where it passes.
        if (event['hidden'] == true && test.errors.isEmpty) continue;
        (ran[test.suite] ??= []).add((name: test.name, errors: test.errors));
    }
  }
  if (ran.isEmpty) fail('dart test: ${result.stdout}${result.stderr}');
  return ran;
}
