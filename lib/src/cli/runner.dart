/// The command-line interface, over a [CliIo] so that it runs the same against
/// the real system and in memory in tests.
library;

import 'dart:convert';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:io/ansi.dart';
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

/// Exit code: `check` found a file that `generate` would change.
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
    final json = runner.json;
    if (json != null) {
      cli.out.writeln(
        jsonEncode({
          'ok': false,
          'error': {'at': e.at, 'message': e.message},
          'exitCode': e.code,
        }),
      );
    }
    cli.err.writeln(
      runner.style.error(e.at == null ? e.message : '${e.at}: ${e.message}'),
    );
    return e.code;
  } on Object catch (e, st) {
    cli.err.writeln(runner.style.error('internal error (a bug in igata): $e'));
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

/// ANSI styling of stderr, or none.
final class const _Style(final bool enabled) {
  String _wrap(AnsiCode code, String text) =>
      overrideAnsiOutput(enabled, () => code.wrap(text)!);

  String error(String text) => _wrap(red, text);
  String warning(String text) => _wrap(yellow, text);
  String info(String text) => _wrap(cyan, text);
}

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
      )
      ..addFlag(
        'json',
        negatable: false,
        help: 'Print the result as one JSON object on stdout.',
      );
    addCommand(_GenerateCommand(this));
    addCommand(_CheckCommand(this));
    addCommand(_InitCommand(this));
  }

  bool verbose = false;

  /// The JSON result being built, under `--json`.
  Map<String, Object?>? json;

  late final _Style style = _Style(io.useAnsi);

  @override
  String get invocation => 'igata <command> [arguments]';

  @override
  String? get usageFooter =>
      '\nExit codes: 0 success, 1 check found a difference, 64 usage error, '
      '65 an error in the document, 70 a bug in igata, 73 init would '
      'overwrite a file, 74 a file cannot be written, 78 a config or input '
      'file cannot be read.';

  @override
  void printUsage() => io.out.writeln(usage);

  @override
  Future<int?> runCommand(ArgResults topLevelResults) async {
    verbose = topLevelResults.flag('verbose');
    if (topLevelResults.flag('json')) json = {};
    if (topLevelResults.flag('version')) {
      if (json != null) {
        io.out.writeln(jsonEncode({'ok': true, 'version': packageVersion}));
      } else {
        io.out.writeln('igata $packageVersion');
      }
      return ExitCode.success.code;
    }
    if (topLevelResults.command == null &&
        !topLevelResults.flag('help') &&
        topLevelResults.rest.isEmpty) {
      throw UsageException('Missing command.', usage);
    }
    return await super.runCommand(topLevelResults);
  }

  /// Prints a warning or note to stderr, unless `--json` collects it.
  void diagnose(Diagnostic d, String kind) {
    final line = '${d.at}: $kind: ${d.message}';
    io.err.writeln(kind == 'warning' ? style.warning(line) : style.info(line));
  }
}

/// What `generate` and `check` share: their options and the generation.
abstract base class _GenerateBase(final _Runner app) extends Command<int> {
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
        'naming',
        allowed: [for (final n in Naming.values) n.cliName],
        help:
            'How operations are named: by operationId, or by method and path '
            '(default: operation-id).',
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
        'omittable',
        defaultsTo: true,
        help:
            'Type optional nullable properties as Omittable<T?>, which tells '
            'a missing key from null (--no-omittable: T?).',
      )
      ..addFlag(
        'omit-version',
        help: "Leave igata's version out of the first line of each file.",
      );
  }

  CliIo get io => app.io;

  @override
  String get invocation => 'igata $name [input | - for stdin] [options]';

  @override
  void printUsage() => io.out.writeln(usage);

  /// The files `generate` writes for the arguments: path → content.
  Future<Map<String, String>> generateFiles() async {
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
    // The document's path, or null for stdin.
    final String? inputPath;
    final String inputLabel;
    if (results.rest case ['-']) {
      inputLabel = 'stdin';
      inputPath = null;
    } else if (results.rest.isNotEmpty) {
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
      naming: pick('naming', Naming.parse, config.naming, Naming.operationId),
      name: pick('name', (s) => s, config.name, 'Api'),
      client: pick('client', (s) => s, config.client, 'client.dart'),
      looseNullable: flag('loose-nullable', config.looseNullable, false),
      binaryFormat: flag('binary-format', config.binaryFormat, false),
      omittable: flag('omittable', config.omittable, true),
      version: packageVersion,
      omitVersion: flag('omit-version', config.omitVersion, false),
    );
    if (!RegExp(r'^[A-Z][A-Za-z0-9]*$').hasMatch(options.name)) {
      usageException(
        '--name must be a Dart type name in PascalCase, not ${options.name}.',
      );
    }

    final code = ExitCode.config.code;
    final GenerateResult result;
    try {
      result = inputPath == null
          // stdin has no location, from which other files would be found.
          ? generate(
              _text(await io.readStdin(), inputLabel, code),
              url: p.toUri(p.join(cwd, '-')),
              read: (_) => throw const _ReadError(
                'the document read from stdin has no location',
              ),
              options: options,
            )
          : generate(
              _readText(inputPath, inputLabel, code),
              url: p.toUri(inputPath),
              read: (url) =>
                  _utf8(io.read(p.fromUri(url))) ??
                  (throw const _ReadError('not valid UTF-8')),
              options: options,
            );
    } on GenerateError catch (e) {
      throw _Failure(ExitCode.data.code, e.message, at: e.at);
    }
    final json = app.json;
    if (json != null) {
      json['warnings'] = [
        for (final w in result.warnings) {'at': w.at, 'message': w.message},
      ];
      json['infos'] = [
        for (final i in result.infos) {'at': i.at, 'message': i.message},
      ];
    } else {
      for (final w in result.warnings) {
        app.diagnose(w, 'warning');
      }
      for (final i in result.infos) {
        app.diagnose(i, 'info');
      }
    }
    final files = {
      for (final entry in result.files.entries)
        p.join(outputDir, entry.key): entry.value,
    };
    // The runtime, where the client import names a file next to the output
    // and there is none yet.
    final client = options.client;
    if (!client.contains(':') && client.endsWith('.dart')) {
      final clientPath = p.normalize(p.join(outputDir, p.fromUri(client)));
      if (!io.exists(clientPath)) {
        files[clientPath] = _owned(clientTemplate, options.omitVersion);
      }
    }
    return files;
  }

  /// [path]'s text; a missing or unreadable file fails with [code].
  String _readText(String path, String label, int code) {
    final List<int> bytes;
    try {
      bytes = io.read(path);
    } on CliIoException catch (e) {
      throw _Failure(code, e.message, at: label);
    }
    return _text(bytes, label, code);
  }

  /// [bytes] as UTF-8 text; else it fails with [code], at [label].
  String _text(List<int> bytes, String label, int code) =>
      _utf8(bytes) ?? (throw _Failure(code, 'not valid UTF-8', at: label));

  /// The path [path] as reported: relative to the working directory.
  String label(String path) => p.relative(path, from: io.currentDirectory);
}

/// A referenced file that cannot be read; the message is reported after its
/// name.
final class const _ReadError(final String message) implements Exception {
  @override
  String toString() => message;
}

/// [source], a file the project owns (the runtime, an adapter), with the
/// line that says which igata wrote it first, its version left out where
/// [omitVersion].
String _owned(String source, bool omitVersion) =>
    '// Written by igata${omitVersion ? '' : ' $packageVersion'}. '
    'This file is yours to edit.\n'
    '$source';

/// [bytes] as UTF-8 text, or `null`.
String? _utf8(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return null;
  }
}

final class _GenerateCommand(super.app) extends _GenerateBase {
  @override
  String get name => 'generate';

  @override
  String get description =>
      'Write the client for an OpenAPI document: api.dart, '
      'models.igata.dart, operations.igata.dart (and client.dart when '
      'missing).';

  @override
  Future<int> run() async {
    final files = await generateFiles();
    final written = <String>[];
    for (final entry in files.entries) {
      try {
        io.write(entry.key, entry.value);
      } on CliIoException catch (e) {
        throw _Failure(ExitCode.ioError.code, e.message, at: label(entry.key));
      }
      written.add(label(entry.key));
    }
    final json = app.json;
    if (json != null) {
      io.out.writeln(jsonEncode({'ok': true, 'written': written, ...json}));
    } else {
      for (final path in written) {
        io.out.writeln('wrote $path');
      }
    }
    return ExitCode.success.code;
  }
}

final class _CheckCommand(super.app) extends _GenerateBase {
  @override
  String get name => 'check';

  @override
  String get description =>
      'Exit with 1 when generate would change the output directory (CI).';

  @override
  Future<int> run() async {
    final files = await generateFiles();
    final outdated = <String>[];
    for (final entry in files.entries) {
      String? current;
      try {
        current = utf8.decode(io.read(entry.key));
      } on CliIoException {
        current = null;
      } on FormatException {
        current = null;
      }
      if (current != entry.value) outdated.add(label(entry.key));
    }
    final json = app.json;
    if (json != null) {
      io.out.writeln(
        jsonEncode({'ok': outdated.isEmpty, 'outOfDate': outdated, ...json}),
      );
    }
    for (final path in outdated) {
      io.err.writeln(app.style.error('$path: out of date; run igata generate'));
    }
    return outdated.isEmpty ? ExitCode.success.code : outOfDate;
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
        help: 'Also write an HttpFetch over this HTTP library.',
      )
      ..addFlag(
        'config',
        negatable: false,
        help: 'Also write $configFile in the current directory.',
      )
      ..addFlag(
        'omit-version',
        negatable: false,
        help: "Leave igata's version out of the first line of each file.",
      )
      ..addFlag('force', abbr: 'f', negatable: false, help: 'Overwrite files.');
  }

  CliIo get io => app.io;

  @override
  String get name => 'init';

  @override
  String get description =>
      'Write the runtime (client.dart), which is yours to edit, and '
      'optionally an adapter and $configFile.';

  @override
  void printUsage() => io.out.writeln(usage);

  @override
  Future<int> run() async {
    final results = argResults!;
    if (results.rest.isNotEmpty) {
      usageException('Unexpected argument: ${results.rest.first}');
    }
    final cwd = io.currentDirectory;
    final output = results.option('output')!;
    final dir = p.normalize(p.join(cwd, output));
    final omitVersion = results.flag('omit-version');
    final files = <String, String>{
      p.join(dir, 'client.dart'): _owned(clientTemplate, omitVersion),
    };
    if (results.option('adapter') case final adapter?) {
      final (file, source) = adapterTemplates[adapter]!;
      files[p.join(dir, file)] = _owned(source, omitVersion);
    }
    if (results.flag('config')) {
      files[p.join(cwd, configFile)] = configTemplate(
        output: p.posix.joinAll(p.split(p.relative(dir, from: cwd))),
      );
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
    final written = <String>[];
    for (final entry in files.entries) {
      final shown = p.relative(entry.key, from: cwd);
      try {
        io.write(entry.key, entry.value);
      } on CliIoException catch (e) {
        throw _Failure(ExitCode.ioError.code, e.message, at: shown);
      }
      written.add(shown);
    }
    if (app.json != null) {
      io.out.writeln(jsonEncode({'ok': true, 'written': written}));
    } else {
      for (final path in written) {
        io.out.writeln('wrote $path');
      }
    }
    return ExitCode.success.code;
  }
}
