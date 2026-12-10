// Checks that the tests reach all of lib/: every line, and every branch
// (AGENTS.md rule 4).
//
//   dart run tool/coverage.dart [test paths]
//
// Runs `dart test` with line and branch coverage of lib/ into
// coverage/lcov.info. The runtime, lib/src/runtime/client.dart, runs only in
// the package test/roundtrip_test.dart builds for the plain round trips, as
// its lib/client.dart: the environment variable IGATA_RUNTIME_COVERAGE has
// that test measure it there, into coverage/runtime.info, which is read as the
// runtime's. Prints each line no test runs and each branch no test takes, and
// exits with 1 where there is one. With test paths, only those tests run, and
// the runtime is reported where they run it.
import 'dart:io';

import 'package:cli_util/cli_util.dart';
import 'package:path/path.dart' as p;

const _report = 'coverage/lcov.info';
const _runtimeReport = 'coverage/runtime.info';
const _runtime = 'lib/src/runtime/client.dart';

Future<void> main(List<String> paths) async {
  for (final path in [_report, _runtimeReport]) {
    final file = File(path);
    if (file.existsSync()) file.deleteSync();
  }
  final tests = await Process.start(
    dartExecutable!,
    [
      'test',
      ...paths,
      '--coverage-path=$_report',
      '--branch-coverage',
      '--reporter=failures-only',
    ],
    environment: {'IGATA_RUNTIME_COVERAGE': p.absolute(_runtimeReport)},
    mode: ProcessStartMode.inheritStdio,
  );
  if (await tests.exitCode != 0) {
    exitCode = 1;
    return;
  }
  final missed = <String, Map<int, String>>{};
  _read(File(_report).readAsStringSync(), p.relative, missed);
  final runtime = File(_runtimeReport);
  if (runtime.existsSync()) {
    _read(
      runtime.readAsStringSync(),
      (path) => p.basename(path) == 'client.dart' ? _runtime : null,
      missed,
    );
  }
  if (paths.isEmpty && !missed.containsKey(_runtime)) {
    stderr.writeln(
      '$_runtimeReport: test/roundtrip_test.dart measured no runtime',
    );
    exitCode = 1;
    return;
  }
  var lines = 0;
  var branches = 0;
  for (final path in missed.keys.toList()..sort()) {
    final at = missed[path]!;
    for (final line in at.keys.toList()..sort()) {
      final what = at[line]!;
      if (what.isEmpty) continue;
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

/// Reads the LCOV [report] into [missed]: by the path [file] gives a file of
/// it (none: the file is not read), by line, `not run`, `a branch not taken`,
/// or empty where the line and its branches are reached.
void _read(
  String report,
  String? Function(String path) file,
  Map<String, Map<int, String>> missed,
) {
  Map<int, String>? at;
  final branchesOut = <int>{};
  for (final record in report.split('\n')) {
    final colon = record.indexOf(':');
    final key = colon < 0 ? record : record.substring(0, colon);
    final value = colon < 0 ? '' : record.substring(colon + 1);
    switch (key) {
      case 'SF':
        final path = file(value);
        at = path == null ? null : (missed[path] ??= {});
        branchesOut.clear();
      case 'DA' when at != null:
        final [line, hits, ...] = value.split(',');
        at[int.parse(line)] = int.parse(hits) == 0 ? 'not run' : '';
      case 'BRDA' when at != null:
        final [line, _, _, taken] = value.split(',');
        if (taken == '-' || int.parse(taken) == 0) {
          branchesOut.add(int.parse(line));
        }
      case 'end_of_record' when at != null:
        for (final line in branchesOut) {
          if (at[line] != 'not run') at[line] = 'a branch not taken';
        }
    }
  }
}
