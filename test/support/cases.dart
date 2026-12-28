import 'dart:convert';
import 'dart:io';

import 'package:igata/src/options.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// The case directories of test/[kind], sorted.
List<String> cases(String kind) {
  final root = Directory(p.join('test', kind));
  final dirs =
      root.listSync().whereType<Directory>().map((d) => d.path).toList()
        ..sort();
  if (dirs.isEmpty) throw StateError('no cases in ${root.path}');
  return dirs;
}

/// The input file of the case [dir] and its text.
(String, String) readInput(String dir) {
  for (final name in ['input.json', 'input.yaml']) {
    final file = File(p.join(dir, name));
    if (file.existsSync()) return (name, file.readAsStringSync());
  }
  throw StateError('no input.json or input.yaml in $dir');
}

/// The spec cases of schemas no operation reaches, read as they are written.
const _asWritten = {'no-paths', 'unused-schemas'};

/// Where the paths of the operations [readSpec] adds start.
const usingPath = '/using/';

/// The input file of the spec case [dir] and its text, with an operation for
/// each schema in `components.schemas` that sends and receives it: only the
/// types operations reach are declared, and most cases are of schemas alone.
(String, String) readSpec(String dir) {
  final (name, text) = readInput(dir);
  if (_asWritten.contains(p.basename(dir))) return (name, text);
  final document = loadYaml(text) as Map;
  final schemas = (document['components'] as Map?)?['schemas'] as Map?;
  if (schemas == null || schemas.isEmpty) return (name, text);
  final using = [
    for (final (i, key) in schemas.keys.indexed)
      '"$usingPath$i": ${jsonEncode({
        'put': {
          'requestBody': {'content': _json('$key')},
          'responses': {
            '200': {'description': '', 'content': _json('$key')},
          },
        },
      })}',
  ];
  final all = using.join(', ');
  for (final (paths, replaced) in [
    (
      RegExp(r'"paths": ?\{\}|^paths: ?\{\}', multiLine: true),
      '"paths": {$all}',
    ),
    (RegExp(r'^  "paths": \{$', multiLine: true), '"paths": {$all,'),
    (RegExp(r'^paths:$', multiLine: true), 'paths:\n  ${using.join('\n  ')}'),
    // None: before the first key.
    (RegExp(r'^\{'), '{"paths": {$all},'),
    (RegExp('^'), '"paths": {$all}\n'),
  ]) {
    if (paths.hasMatch(text)) {
      return (name, text.replaceFirst(paths, replaced));
    }
  }
  throw StateError('unreachable');
}

Map<String, Object?> _json(String schema) => {
  'application/json': {
    'schema': {
      r'$ref':
          '#/components/schemas/'
          '${Uri.encodeComponent(schema.replaceAll('~', '~0').replaceAll('/', '~1'))}',
    },
  },
};

/// The options of the case [dir] (options.json), with the version left out
/// of the first line.
GenerateOptions readOptions(String dir) {
  final file = File(p.join(dir, 'options.json'));
  if (!file.existsSync()) return const GenerateOptions(version: 'test');
  final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  for (final key in json.keys) {
    if (!const [
      'serializer',
      'name',
      'client',
      'looseNullable',
      'binaryFormat',
    ].contains(key)) {
      throw StateError('unknown option $key in ${file.path}');
    }
  }
  return GenerateOptions(
    serializer: switch (json['serializer']) {
      final String s => Serializer.parse(s)!,
      _ => Serializer.plain,
    },
    name: json['name'] as String? ?? 'Api',
    client: json['client'] as String? ?? 'client.dart',
    looseNullable: json['looseNullable'] as bool? ?? false,
    binaryFormat: json['binaryFormat'] as bool? ?? false,
    version: 'test',
  );
}
