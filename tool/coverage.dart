// Checks that the tests reach all of lib/: every line, and every branch
// (AGENTS.md rule 4).
//
//   dart run tool/coverage.dart [test paths]
//
// Runs `dart test` with line and branch coverage into coverage/json, as
// package:coverage's JSON, and reads it with package:coverage, which `dart
// test` writes it with: what a hit count means, how the suites' counts add up
// and which lines `// coverage:ignore` leaves out are its. The runtime,
// lib/src/runtime/client.dart, runs only in the package
// test/roundtrip_test.dart builds for the plain round trips, as its
// lib/client.dart: the environment variable IGATA_RUNTIME_COVERAGE has that
// test write its coverage into coverage/runtime, which is read as the
// runtime's. Writes the whole as LCOV to coverage/lcov.info (for Codecov),
// prints each line of lib/ no test runs and each branch no test takes, and
// exits with 1 where there is one. With test paths, only those tests run, and
// the runtime is reported where they run it.
import 'dart:io';

import 'package:cli_util/cli_util.dart';
import 'package:coverage/coverage.dart';
import 'package:path/path.dart' as p;

const _json = 'coverage/json';
const _runtimeJson = 'coverage/runtime';
const _report = 'coverage/lcov.info';
const _runtime = 'package:igata/src/runtime/client.dart';

Future<void> main(List<String> paths) async {
  for (final path in [_json, _runtimeJson]) {
    final dir = Directory(path);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
  final tests = await Process.start(
    dartExecutable!,
    [
      'test',
      ...paths,
      '--coverage=$_json',
      '--branch-coverage',
      '--reporter=failures-only',
    ],
    environment: {'IGATA_RUNTIME_COVERAGE': p.absolute(_runtimeJson)},
    mode: ProcessStartMode.inheritStdio,
  );
  if (await tests.exitCode != 0) {
    exitCode = 1;
    return;
  }
  final hits = await HitMap.parseFiles(_files(_json));
  // The round-trip package's lib/client.dart is the runtime.
  final runtime = await HitMap.parseFiles(_files(_runtimeJson));
  hits.merge({
    for (final MapEntry(:key, :value) in runtime.entries)
      if (RegExp(r'^package:[^/]+/client\.dart$').hasMatch(key))
        _runtime: value,
  });
  if (paths.isEmpty && !hits.containsKey(_runtime)) {
    stderr.writeln(
      '$_runtimeJson: test/roundtrip_test.dart measured no runtime',
    );
    exitCode = 1;
    return;
  }
  final resolver = await Resolver.create(packagePath: '.');
  final reached = hits.filterIgnored(
    ignoredLinesInFilesCache: {},
    resolver: resolver,
  );
  File(_report)
    ..createSync(recursive: true)
    ..writeAsStringSync(reached.formatLcov(resolver, reportOn: ['lib/']));
  var lines = 0;
  var branches = 0;
  for (final source in reached.keys.toList()..sort()) {
    if (!source.startsWith('package:igata/')) continue;
    final path = 'lib/${source.substring('package:igata/'.length)}';
    final map = reached[source]!;
    final notRun = {
      for (final MapEntry(:key, :value) in map.lineHits.entries)
        if (value == 0) key,
    };
    final missed = <int, String>{
      for (final line in notRun) line: 'not run',
      for (final MapEntry(:key, :value) in (map.branchHits ?? {}).entries)
        if (value == 0 && !notRun.contains(key)) key: 'a branch not taken',
    };
    for (final line in missed.keys.toList()..sort()) {
      final what = missed[line]!;
      stdout.writeln('$path:$line: $what');
      if (what == 'not run') {
        lines++;
      } else {
        branches++;
      }
    }
  }
  if (lines + branches == 0) {
    stdout.writeln('Every line and branch of lib/ is reached.');
  } else {
    stdout.writeln('$lines lines not run, $branches branches not taken.');
    exitCode = 1;
  }
}

/// The JSON files `dart test --coverage` wrote under [dir], none where it
/// wrote none.
List<File> _files(String dir) => [
  if (Directory(dir).existsSync())
    for (final entity in Directory(dir).listSync(recursive: true))
      if (entity is File && entity.path.endsWith('.json')) entity,
];
