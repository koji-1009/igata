/// `igata.yaml`: the options of `generate` and `check`, flat.
library;

import 'package:yaml/yaml.dart';

import '../options.dart';

/// The default config file's name.
const configFile = 'igata.yaml';

/// A config file that cannot be read: a syntax error, an unknown key or a
/// value of the wrong kind.
final class ConfigException implements Exception {
  /// Creates the exception.
  const ConfigException(this.at, this.message);

  /// Where: `igata.yaml:3:1` or `igata.yaml`.
  final String at;

  /// What.
  final String message;
}

/// The options a config file sets; `null` where it sets none.
final class Config {
  /// Creates a config.
  const Config({
    this.input,
    this.output,
    this.serializer,
    this.naming,
    this.name,
    this.client,
    this.looseNullable,
    this.omittable,
    this.omitVersion,
  });

  /// The document, relative to the config file.
  final String? input;

  /// The output directory, relative to the config file.
  final String? output;

  /// `serializer`.
  final Serializer? serializer;

  /// `naming`.
  final Naming? naming;

  /// `name`.
  final String? name;

  /// `client`.
  final String? client;

  /// `loose_nullable`.
  final bool? looseNullable;

  /// `omittable`.
  final bool? omittable;

  /// `omit_version`.
  final bool? omitVersion;

  /// The keys a config file may have.
  static const keys = [
    'input',
    'output',
    'serializer',
    'naming',
    'name',
    'client',
    'loose_nullable',
    'omittable',
    'omit_version',
  ];

  /// Reads the config file [label] (its name as reported) from [text].
  /// Throws [ConfigException].
  factory Config.parse(String text, String label) {
    final Object? root;
    try {
      root = loadYaml(text, sourceUrl: Uri.file(label));
    } on YamlException catch (e) {
      final start = e.span!.start;
      throw ConfigException(
        '$label:${start.line + 1}:${start.column + 1}',
        e.message,
      );
    }
    if (root == null) return const Config();
    if (root is! YamlMap) {
      throw ConfigException(label, 'a config file is a mapping of options');
    }
    final map = root;
    String where(YamlNode node) {
      final start = node.span.start;
      return '$label:${start.line + 1}:${start.column + 1}';
    }

    String at(String key) => where(map.nodes[key]!);

    for (final key in map.nodes.keys.cast<YamlNode>()) {
      final value = key.value;
      if (value is! String || !keys.contains(value)) {
        throw ConfigException(
          where(key),
          'unknown option $value (options: ${keys.join(', ')})',
        );
      }
    }
    String? string(String key) {
      final value = map[key];
      if (value == null) return null;
      if (value is! String || value.isEmpty) {
        throw ConfigException(at(key), '$key must be a non-empty string');
      }
      return value;
    }

    bool? boolean(String key) {
      final value = map[key];
      if (value == null) return null;
      if (value is! bool) {
        throw ConfigException(at(key), '$key must be true or false');
      }
      return value;
    }

    T? choice<T>(String key, T? Function(String) parse, List<String> names) {
      final text = string(key);
      if (text == null) return null;
      final value = parse(text);
      if (value == null) {
        throw ConfigException(
          at(key),
          '$key must be one of ${names.join(', ')}, not $text',
        );
      }
      return value;
    }

    return Config(
      input: string('input'),
      output: string('output'),
      serializer: choice('serializer', Serializer.parse, [
        for (final s in Serializer.values) s.cliName,
      ]),
      naming: choice('naming', Naming.parse, [
        for (final n in Naming.values) n.cliName,
      ]),
      name: string('name'),
      client: string('client'),
      looseNullable: boolean('loose_nullable'),
      omittable: boolean('omittable'),
      omitVersion: boolean('omit_version'),
    );
  }
}

/// The text `igata init --config` writes.
String configTemplate({required String output}) =>
    '''
# igata generate / check read this file from the current directory (or the
# one --config names). Paths are relative to it; command-line options win.
input: openapi.yaml
output: $output
# serializer: plain          # plain | freezed | dart_mappable
# naming: operation-id       # operation-id | method-path
# name: Api                  # ApiSchema, ApiServers, ApiOperations
# client: client.dart        # the runtime's import URI from the output directory
# loose_nullable: false      # read 3.0 nullable: true as "this schema or null"
# omittable: true            # Omittable<T?> for optional nullable properties
# omit_version: false        # leave the version out of each file's first line
''';
