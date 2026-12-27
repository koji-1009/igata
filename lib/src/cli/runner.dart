/// The command-line interface, over a [CliIo] so that it runs the same against
/// the real system and in memory in tests.
library;

import 'dart:convert';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:io/io.dart' show ExitCode;
import 'package:path/path.dart' as p;
import 'package:stack_trace/stack_trace.dart';

import '../config/config.dart';
import '../diagnostics.dart';
import '../generate.dart';
import '../options.dart';
import '../templates/templates.dart';
import '../version.dart';
import 'io.dart';

/// Exit code: `generate --check` found a file that differs.
const outOfDate = 1;

/// Runs the CLI with [args] and returns the exit code. Errors go to [io]'s
/// `err`; nothing calls `exit`.
Future<int> runIgataCli(List<String> args, {CliIo? io}) async {
  final cli = io ?? SystemIo();
  final runner = _Runner(cli);
  try {
    return await runner.run(args) ?? ExitCode.success.code;
  } on UsageException catch (e) {
    cli.err
      ..writeln(e.message)
      ..writeln()
      ..writeln(e.usage);
    return ExitCode.usage.code;
  } on _Failure catch (e) {
    cli.err.writeln(e.at == null ? e.message : '${e.at}: ${e.message}');
    return e.code;
  } on Object catch (e, st) {
    cli.err.writeln('internal error (a bug in igata): $e');
    if (runner.verbose) {
      cli.err.writeln(Trace.from(st).terse);
    } else {
      cli.err.writeln('Run with --verbose for the stack trace.');
    }
    return ExitCode.software.code;
  }
}

/// An error reported as `at: message` with an exit code.
final class _Failure(final int code, final String message, {final String? at})
    implements Exception;

final class _Runner(final CliIo io) extends CommandRunner<int> {
  this
    : super(
        'igata',
        'Typed Dart API clients from OpenAPI 3.0 / 3.1 / 3.2 documents.',
      ) {
    argParser
      ..addFlag(
        'version',
        negatable: false,
        help: 'Print the version and exit.',
      )
      ..addFlag(
        'verbose',
        abbr: 'v',
        negatable: false,
        help: 'Print the stack trace of an internal error.',
      );
    addCommand(_GenerateCommand(this));
    addCommand(_InitCommand(this));
  }

  bool verbose = false;

  @override
  String get invocation => 'igata <command> [arguments]';

  @override
  String? get usageFooter =>
      '\nExit codes: 0 success, 1 generate --check found a difference, '
      '64 usage error, 65 an error in the document, 70 a bug in igata, '
      '73 init would overwrite a file, 74 a file cannot be written, 78 a '
      'config or input file cannot be read.';

  @override
  void printUsage() => io.out.writeln(usage);

  @override
  Future<int?> runCommand(ArgResults topLevelResults) async {
    verbose = topLevelResults.flag('verbose');
    if (topLevelResults.flag('version')) {
      io.out.writeln('igata $packageVersion');
      return ExitCode.success.code;
    }
    if (topLevelResults.command == null &&
        !topLevelResults.flag('help') &&
        topLevelResults.rest.isEmpty) {
      throw UsageException('Missing command.', usage);
    }
    return await super.runCommand(topLevelResults);
  }
}

final class _GenerateCommand(final _Runner app) extends Command<int> {
  this {
    argParser
      ..addOption(
        'output',
        abbr: 'o',
        valueHelp: 'dir',
        help: 'The output directory (config: output).',
      )
      ..addOption(
        'config',
        abbr: 'c',
        valueHelp: 'file',
        help: 'The config file (default: $configFile, if there is one).',
      )
      ..addOption(
        'serializer',
        abbr: 's',
        allowed: [for (final s in Serializer.values) s.cliName],
        help: 'How models are written (default: plain).',
      )
      ..addOption(
        'name',
        valueHelp: 'Api',
        help: "The prefix of the API's own names: <name>Schema, <name>Servers.",
      )
      ..addOption(
        'client',
        valueHelp: 'uri',
        help:
            'The import URI of the runtime from the output directory '
            '(default: client.dart, written there if missing).',
      )
      ..addFlag(
        'loose-nullable',
        help:
            'In 3.0, read nullable: true as "this schema or null", even where '
            'OpenAPI 3.0.3 gives it no effect.',
      )
      ..addFlag(
        'binary-format',
        help:
            'In 3.1 and 3.2, read format: binary as bytes, as 3.0 does, where '
            'OpenAPI 3.1 makes it a string.',
      )
      ..addFlag(
        'only-used',
        help:
            'Declare only the types the operations reach, not every schema of '
            'components.schemas.',
      )
      ..addFlag(
        'check',
        negatable: false,
        help:
            'Write nothing; exit with 1 where a generated file differs from '
            'what generate would write (CI).',
      );
  }

  CliIo get io => app.io;

  @override
  String get name => 'generate';

  @override
  String get description =>
      'Write the client for an OpenAPI document: api.dart, '
      'models.igata.dart, operations.igata.dart (and client.dart when '
      'missing).';

  @override
  String get invocation => 'igata generate [input] [options]';

  @override
  void printUsage() => io.out.writeln(usage);

  @override
  Future<int> run() async {
    final check = argResults!.flag('check');
    final files = generateFiles(runtime: !check);
    return check ? _compare(io, files) : _write(io, files);
  }

  /// The files to write for the arguments: path → content; the runtime
  /// too, where [runtime] and it is missing.
  Map<String, String> generateFiles({required bool runtime}) {
    final results = argResults!;
    final cwd = io.currentDirectory;
    // The config file: named, or igata.yaml when there is one.
    final named = results.option('config');
    final configPath = named == null
        ? (io.exists(p.join(cwd, configFile)) ? p.join(cwd, configFile) : null)
        : p.normalize(p.join(cwd, named));
    var config = const Config();
    if (configPath != null) {
      final label = named ?? configFile;
      final text = _readText(configPath, label, ExitCode.config.code);
      try {
        config = Config.parse(text, label);
      } on ConfigException catch (e) {
        throw _Failure(ExitCode.config.code, e.message, at: e.at);
      }
    }
    final configDir = configPath == null ? cwd : p.dirname(configPath);

    if (results.rest.length > 1) {
      usageException('Unexpected argument: ${results.rest[1]}');
    }
    final String inputPath;
    final String inputLabel;
    if (results.rest.isNotEmpty) {
      inputLabel = results.rest.single;
      inputPath = p.normalize(p.join(cwd, inputLabel));
    } else if (config.input case final input?) {
      inputPath = p.normalize(p.join(configDir, input));
      inputLabel = p.relative(inputPath, from: cwd);
    } else {
      usageException(
        'Missing input: name the OpenAPI document or set input in $configFile.',
      );
    }
    final String outputDir;
    if (results.option('output') case final output?) {
      outputDir = p.normalize(p.join(cwd, output));
    } else if (config.output case final output?) {
      outputDir = p.normalize(p.join(configDir, output));
    } else {
      usageException(
        'Missing output: give -o <dir> or set output in $configFile.',
      );
    }

    T pick<T>(
      String option,
      T? Function(String) parse,
      T? fromConfig,
      T fallback,
    ) {
      final text = results.option(option);
      if (text != null) return parse(text) as T;
      return fromConfig ?? fallback;
    }

    bool flag(String option, bool? fromConfig, bool fallback) {
      if (results.wasParsed(option)) return results.flag(option);
      return fromConfig ?? fallback;
    }

    final options = GenerateOptions(
      serializer: pick(
        'serializer',
        Serializer.parse,
        config.serializer,
        Serializer.plain,
      ),
      name: pick('name', (s) => s, config.name, 'Api'),
      client: pick('client', (s) => s, config.client, 'client.dart'),
      looseNullable: flag('loose-nullable', config.looseNullable, false),
      binaryFormat: flag('binary-format', config.binaryFormat, false),
      onlyUsed: flag('only-used', config.onlyUsed, false),
      version: packageVersion,
    );
    if (!isTypeName(options.name)) {
      usageException(
        '--name must be a Dart type name in PascalCase, not ${options.name}.',
      );
    }
    if (options.client.isEmpty) {
      usageException('--client must be a non-empty URI.');
    }

    final GenerateResult result;
    try {
      result = generate(
        _readText(inputPath, inputLabel, ExitCode.config.code),
        url: p.toUri(inputPath),
        read: (url) =>
            _utf8(io.read(p.fromUri(url))) ??
            (throw const _ReadError('not valid UTF-8')),
        options: options,
      );
    } on GenerateError catch (e) {
      throw _Failure(ExitCode.data.code, e.message, at: e.at);
    }
    for (final w in result.warnings) {
      _diagnose(w, 'warning');
    }
    for (final i in result.infos) {
      _diagnose(i, 'info');
    }
    final files = {
      for (final entry in result.files.entries)
        p.join(outputDir, entry.key): entry.value,
    };
    // The runtime, where the client import names a file next to the output
    // and there is none yet.
    final client = options.client;
    if (runtime && !client.contains(':') && client.endsWith('.dart')) {
      final clientPath = p.normalize(p.join(outputDir, p.fromUri(client)));
      if (!io.exists(clientPath)) files[clientPath] = _owned(clientTemplate);
    }
    return files;
  }

  /// Prints a warning or note to stderr.
  void _diagnose(Diagnostic d, String kind) =>
      io.err.writeln('${d.at}: $kind: ${d.message}');

  /// [path]'s text; a missing or unreadable file fails with [code].
  String _readText(String path, String label, int code) {
    final List<int> bytes;
    try {
      bytes = io.read(path);
    } on CliIoException catch (e) {
      throw _Failure(code, e.message, at: label);
    }
    return _utf8(bytes) ?? (throw _Failure(code, 'not valid UTF-8', at: label));
  }
}

/// A referenced file that cannot be read; the message is reported after its
/// name.
final class const _ReadError(final String message) implements Exception {
  @override
  String toString() => message;
}

/// [source], a file the project owns (the runtime, an adapter), with the
/// line that says which igata wrote it first.
String _owned(String source) =>
    '// Written by igata $packageVersion. This file is yours to edit.\n'
    '$source';

/// [bytes] as UTF-8 text, or `null`.
String? _utf8(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return null;
  }
}

final class _InitCommand(final _Runner app) extends Command<int> {
  this {
    argParser
      ..addOption(
        'output',
        abbr: 'o',
        valueHelp: 'dir',
        defaultsTo: 'lib/api',
        help: 'The directory client.dart is written to.',
      )
      ..addOption(
        'adapter',
        abbr: 'a',
        allowed: adapterTemplates.keys.toList(),
        help: 'Also write an IgataHttpFetch over this HTTP library.',
      )
      ..addFlag('force', abbr: 'f', negatable: false, help: 'Overwrite files.');
  }

  CliIo get io => app.io;

  @override
  String get name => 'init';

  @override
  String get description =>
      'Write the runtime (client.dart), which is yours to edit, and '
      'optionally an adapter.';

  @override
  void printUsage() => io.out.writeln(usage);

  @override
  Future<int> run() async {
    final results = argResults!;
    if (results.rest.isNotEmpty) {
      usageException('Unexpected argument: ${results.rest.first}');
    }
    final cwd = io.currentDirectory;
    final dir = p.normalize(p.join(cwd, results.option('output')!));
    final files = <String, String>{
      p.join(dir, 'client.dart'): _owned(clientTemplate),
    };
    if (results.option('adapter') case final adapter?) {
      final (file, source) = adapterTemplates[adapter]!;
      files[p.join(dir, file)] = _owned(source);
    }
    final force = results.flag('force');
    for (final path in files.keys) {
      if (!force && io.exists(path)) {
        throw _Failure(
          ExitCode.cantCreate.code,
          'already exists (use --force to overwrite)',
          at: p.relative(path, from: cwd),
        );
      }
    }
    return _write(io, files);
  }
}

/// Writes [files] (path → content), printing `wrote <path>` for each as it
/// is written, so that those before one that cannot be are named.
int _write(CliIo io, Map<String, String> files) {
  for (final entry in files.entries) {
    final shown = p.relative(entry.key, from: io.currentDirectory);
    try {
      io.write(entry.key, entry.value);
    } on CliIoException catch (e) {
      throw _Failure(ExitCode.ioError.code, e.message, at: shown);
    }
    io.out.writeln('wrote $shown');
  }
  return ExitCode.success.code;
}

/// Compares [files] (path → content) with the files there, writing none:
/// prints `<path>: out of date; run igata generate` on stderr for each that
/// differs, is missing or is not UTF-8, and then returns [outOfDate].
int _compare(CliIo io, Map<String, String> files) {
  var differs = false;
  for (final MapEntry(:key, :value) in files.entries) {
    String? current;
    try {
      current = _utf8(io.read(key));
    } on CliIoException {
      current = null;
    }
    if (current == value) continue;
    differs = true;
    io.err.writeln(
      '${p.relative(key, from: io.currentDirectory)}: out of date; '
      'run igata generate',
    );
  }
  return differs ? outOfDate : ExitCode.success.code;
}
