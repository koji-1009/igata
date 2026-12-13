import 'dart:convert';
import 'dart:io';

import 'package:igata/src/options.dart';
import 'package:path/path.dart' as p;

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

/// The options of the case [dir] (options.json), with the version left out
/// of the first line.
GenerateOptions readOptions(String dir) {
  final file = File(p.join(dir, 'options.json'));
  if (!file.existsSync()) return const GenerateOptions(version: 'test');
  final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  for (final key in json.keys) {
    if (!const [
      'serializer',
      'naming',
      'name',
      'client',
      'looseNullable',
      'binaryFormat',
      'omittable',
    ].contains(key)) {
      throw StateError('unknown option $key in ${file.path}');
    }
  }
  return GenerateOptions(
    serializer: switch (json['serializer']) {
      final String s => Serializer.parse(s)!,
      _ => Serializer.plain,
    },
    naming: switch (json['naming']) {
      final String n => Naming.parse(n)!,
      _ => Naming.operationId,
    },
    name: json['name'] as String? ?? 'Api',
    client: json['client'] as String? ?? 'client.dart',
    looseNullable: json['looseNullable'] as bool? ?? false,
    binaryFormat: json['binaryFormat'] as bool? ?? false,
    omittable: json['omittable'] as bool? ?? true,
    version: 'test',
  );
}
