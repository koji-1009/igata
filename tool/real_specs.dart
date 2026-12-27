// Generates clients for public OpenAPI documents at pinned commits, with the
// CLI compiled ahead of time, and prints how long each run takes; checks that
// each document's YAML form gives the files its JSON form gives, and that
// those have no diagnostics in a package with the recommended lints and
// strict analysis, but HTML in doc comments.
//
// The JSON forms are generated one by one, so that nothing else runs while
// they are timed; the rest runs several at a time.
//
//   dart run tool/real_specs.dart        # every document
//   dart run tool/real_specs.dart 0 4    # the first of four parts, as CI does
//
// Run from the package's root. The documents are downloaded into
// .real-specs/specs once; the package is .real-specs/out. Exits with 1 when
// a document does not generate, its forms differ, or the package has
// diagnostics; a run slower than the goal is marked, not failed.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cli_util/cli_util.dart';
import 'package:path/path.dart' as p;

const _oai =
    'https://raw.githubusercontent.com/OAI/learn.openapis.org/'
    '82b82f372aa185a07ea11bc158619895ab21f741/examples/v3.0';
const _github =
    'https://raw.githubusercontent.com/github/rest-api-description/'
    '2f8f80e47ea4d3292cf4e37ba9d9b25475e06140';
const _stripe =
    'https://raw.githubusercontent.com/stripe/openapi/'
    '6360907ca278d6aecff118df90167e94aaba1437/openapi';
const _openai =
    'https://raw.githubusercontent.com/openai/openai-openapi/'
    '4f17927eb7dc9208b17cfeacf0a125a649850ebc';
const _discord =
    'https://raw.githubusercontent.com/discord/discord-api-spec/'
    '654230017d4f5ee3e6a59a769ffc40cf61001e3f/specs';

/// The documents, by file name, each in the forms its publisher provides.
const _documents = {
  // OpenAPI 3.0: Petstore, GitHub (two versions), Stripe.
  'petstore.json': '$_oai/petstore.json',
  'petstore.yaml': '$_oai/petstore.yaml',
  'petstore-expanded.json': '$_oai/petstore-expanded.json',
  'petstore-expanded.yaml': '$_oai/petstore-expanded.yaml',
  'github.json': '$_github/descriptions/api.github.com/api.github.com.json',
  'github.yaml': '$_github/descriptions/api.github.com/api.github.com.yaml',
  'github-2026-03-10.json':
      '$_github/descriptions/api.github.com/api.github.com.2026-03-10.json',
  'github-2026-03-10.yaml':
      '$_github/descriptions/api.github.com/api.github.com.2026-03-10.yaml',
  // OpenAPI 3.1, with webhooks.
  'github-next.json':
      '$_github/descriptions-next/api.github.com/api.github.com.json',
  'github-next.yaml':
      '$_github/descriptions-next/api.github.com/api.github.com.yaml',
  'stripe.json': '$_stripe/spec3.json',
  'stripe.yaml': '$_stripe/spec3.yaml',
  // OpenAPI 3.1, with propertyNames, not, if and many const.
  'openai.json': '$_openai/openapi.json',
  'openai.yaml': '$_openai/openapi.yaml',
  // OpenAPI 3.1, with many uniqueItems and const; JSON only.
  'discord.json': '$_discord/openapi.json',
};

final _specs = p.join('.real-specs', 'specs');
final _binary = p.join('.real-specs', 'igata');
final _out = p.join('.real-specs', 'out');
final _yaml = p.join('.real-specs', 'yaml');

/// How long one document may take.
const _goal = Duration(seconds: 1);

/// How many processes run at a time: more than four analyze no faster on ten
/// cores.
final _atOnce = min(4, Platform.numberOfProcessors);

const _pubspec = '''
name: real_specs
publish_to: none
environment:
  sdk: ^3.13.0
dev_dependencies:
  lints: any
''';

const _analysisOptions = '''
include: package:lints/recommended.yaml
analyzer:
  language:
    strict-casts: true
    strict-inference: true
    strict-raw-types: true
''';

Future<void> main(List<String> args) async {
  final (part, parts) = args.isEmpty
      ? (0, 1)
      : (int.parse(args[0]), int.parse(args[1]));
  // Each part has every so many of the documents, a YAML form with its JSON
  // form: in the order they are listed, the largest are in different ones.
  final forms = _documents.keys.where((f) => f.endsWith('.json')).toList();
  final files = [
    for (final (i, json) in forms.indexed)
      if (i % parts == part)
        for (final file in [json, p.setExtension(json, '.yaml')])
          if (_documents.containsKey(file)) file,
  ]..sort();

  _write(p.join(_out, 'pubspec.yaml'), _pubspec);
  _write(p.join(_out, 'analysis_options.yaml'), _analysisOptions);
  final cli = p.join('bin', 'igata.dart');
  final (_, compiled, resolved) = await (
    _fetch(files),
    _dart(['compile', 'exe', cli, '-o', _binary], '.'),
    _dart(['pub', 'get', '--offline'], _out),
  ).wait;
  if (!compiled || !resolved) {
    exitCode = 1;
    return;
  }
  // The first run of a binary just built takes some 0.3 s longer than the
  // next ones: it is run once untimed.
  Process.runSync(_binary, ['--version']);
  for (final dir in [p.join(_out, 'lib'), _yaml]) {
    if (Directory(dir).existsSync()) Directory(dir).deleteSync(recursive: true);
  }

  var failed = false;
  for (final file in files.where((f) => f.endsWith('.json'))) {
    if (!await _generate(file, _dirOf(file))) failed = true;
  }
  // Each run writes the runtime where it is missing: not two at once.
  final runtime = File(p.join(_out, 'lib', 'client.dart'));
  if (runtime.existsSync()) {
    _write(p.join(_yaml, 'client.dart'), runtime.readAsStringSync());
  }
  await _each(files.where((f) => f.endsWith('.yaml')), (file) async {
    if (!await _generate(file, _dirOf(file))) failed = true;
  });
  for (final file in files.where((f) => f.endsWith('.yaml'))) {
    final json = _dirOf(file.replaceFirst(RegExp(r'\.yaml$'), '.json'));
    final yaml = _dirOf(file);
    if (!Directory(json).existsSync() || !Directory(yaml).existsSync()) {
      continue;
    }
    final differing = _differing(json, yaml);
    if (differing.isEmpty) {
      stdout.writeln('$file: the same files as the JSON form');
    } else {
      stdout.writeln('$file: not the JSON form\'s: ${differing.join(', ')}');
      failed = true;
    }
  }

  // Analyzed with every lint but the one of HTML in doc comments: the
  // descriptions are their authors' CommonMark, which may have HTML.
  for (final file in files.where((f) => f.endsWith('.json'))) {
    final dir = Directory(_dirOf(file));
    if (!dir.existsSync()) continue;
    for (final entity in dir.listSync()) {
      if (entity is File && entity.path.endsWith('.dart')) {
        entity.writeAsStringSync(
          entity.readAsStringSync().replaceFirst(
            '// ignore_for_file: type=lint\n',
            '// ignore_for_file: unintended_html_in_doc_comment\n',
          ),
        );
      }
    }
  }
  // Each document's directory, and each other file, in a process of its own,
  // the largest first.
  final lib = Directory(p.join(_out, 'lib'));
  final sizes = {
    for (final entity in lib.existsSync() ? lib.listSync() : <File>[])
      p.relative(entity.path, from: _out): _size(entity),
  };
  final paths = sizes.keys.toList()
    ..sort((a, b) => sizes[b]!.compareTo(sizes[a]!));
  await _each([...paths, 'pubspec.yaml', 'analysis_options.yaml'], (
    path,
  ) async {
    if (!await _dart(['analyze', '--fatal-infos', path], _out)) {
      failed = true;
    } else {
      stdout.writeln('$path: no diagnostics');
    }
  });
  exitCode = failed ? 1 : 0;
}

/// Runs [action] on each of [items] in their order, [_atOnce] at a time.
Future<void> _each<T>(
  Iterable<T> items,
  Future<void> Function(T) action,
) async {
  final left = items.iterator;
  Future<void> work() async {
    while (left.moveNext()) {
      await action(left.current);
    }
  }

  await Future.wait([for (var i = 0; i < _atOnce; i++) work()]);
}

/// The bytes of a file, or of the files in a directory.
int _size(FileSystemEntity entity) => switch (entity) {
  File() => entity.lengthSync(),
  Directory() => entity.listSync().fold(0, (sum, e) => sum + _size(e)),
  _ => 0,
};

/// Downloads those of the documents [files] not yet in [_specs].
Future<void> _fetch(List<String> files) async {
  Directory(_specs).createSync(recursive: true);
  final client = HttpClient();
  try {
    await _each(files, (file) async {
      final url = _documents[file]!;
      final target = File(p.join(_specs, file));
      if (target.existsSync() && target.lengthSync() > 0) return;
      stdout.writeln('fetch $file');
      Future<HttpClientResponse> get() async =>
          await (await client.getUrl(Uri.parse(url))).close();
      var response = await get();
      // The host answers 503 at times: asked again after 2, 4, 8 and 16 s.
      for (var s = 2; response.statusCode >= 500 && s <= 16; s *= 2) {
        stdout.writeln('fetch $file again: status ${response.statusCode}');
        await response.drain<void>();
        await Future<void>.delayed(Duration(seconds: s));
        response = await get();
      }
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'status ${response.statusCode}',
          uri: Uri.parse(url),
        );
      }
      final part = File('${target.path}.part');
      await response.pipe(part.openWrite());
      part.renameSync(target.path);
    });
  } finally {
    client.close();
  }
}

/// Where the document [file] is generated: its JSON form in the package,
/// its YAML form beside it.
String _dirOf(String file) {
  final name = p.basenameWithoutExtension(file);
  return file.endsWith('.json')
      ? p.join(_out, 'lib', name)
      : p.join(_yaml, name);
}

/// Generates the document [file] into [dir] with the compiled CLI, and
/// prints how long it took and what it reported. Whether it generated.
Future<bool> _generate(String file, String dir) async {
  final watch = Stopwatch()..start();
  final result = await Process.run(_binary, [
    'generate',
    p.join(_specs, file),
    '-o',
    dir,
    '--client',
    '../client.dart',
  ]);
  watch.stop();
  if (result.exitCode != 0) {
    stdout.writeln('$file: exit code ${result.exitCode}');
    stdout.write(result.stderr);
    return false;
  }
  // stderr has a line `location: warning: message` or `location: info:
  // message` for each.
  final lines = const LineSplitter().convert(result.stderr as String);
  final warnings = lines.where((l) => l.contains(': warning: ')).length;
  final infos = lines.where((l) => l.contains(': info: ')).length;
  final seconds = (watch.elapsedMilliseconds / 1000).toStringAsFixed(2);
  final over = watch.elapsed > _goal ? ' (over ${_goal.inSeconds} s)' : '';
  stdout.writeln('$file: $seconds s$over, $warnings warnings, $infos infos');
  return true;
}

/// The names of the files that differ between the directories [a] and [b],
/// or are in one only.
List<String> _differing(String a, String b) {
  Set<String> names(String dir) => {
    for (final entity in Directory(dir).listSync())
      if (entity is File) p.basename(entity.path),
  };
  return [
    for (final name in ({...names(a), ...names(b)}.toList()..sort()))
      if (!File(p.join(a, name)).existsSync() ||
          !File(p.join(b, name)).existsSync() ||
          File(p.join(a, name)).readAsStringSync() !=
              File(p.join(b, name)).readAsStringSync())
        name,
  ];
}

/// Runs `dart` with [args] in [dir], printing its output where it fails.
/// Whether it succeeded.
Future<bool> _dart(List<String> args, String dir) async {
  final result = await Process.run(
    dartExecutable!,
    args,
    workingDirectory: dir,
  );
  if (result.exitCode == 0) return true;
  stdout.writeln('dart ${args.join(' ')}: exit code ${result.exitCode}');
  stdout.write(result.stdout);
  stdout.write(result.stderr);
  return false;
}

void _write(String path, String text) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(text);
}
