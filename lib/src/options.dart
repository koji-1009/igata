/// @docImport 'generate.dart';
library;

/// How models are written.
enum Serializer(
  /// The name used by the CLI and igata.yaml.
  final String cliName,
) {
  /// Plain Dart classes, no build step.
  plain('plain'),

  /// freezed classes, which give `==`, `hashCode`, `copyWith` and
  /// `toString`, over the same JSON codec (needs build_runner and freezed).
  freezed('freezed'),

  /// dart_mappable classes, which give `==`, `hashCode`, `copyWith` and
  /// `toString`, over the same JSON codec (needs build_runner and
  /// dart_mappable_builder).
  dartMappable('dart_mappable');

  /// The serializer named [name], or `null`.
  static Serializer? parse(String name) {
    for (final s in values) {
      if (s.cliName == name) return s;
    }
    return null;
  }
}

/// How operations are named.
enum Naming(
  /// The name used by the CLI and igata.yaml.
  final String cliName,
) {
  /// By `operationId`, or by method and path without one.
  operationId('operation-id'),

  /// Always by method and path.
  methodPath('method-path');

  /// The naming named [name], or `null`.
  static Naming? parse(String name) {
    for (final n in values) {
      if (n.cliName == name) return n;
    }
    return null;
  }
}

/// Options of [generate]; every one has a default.
final class const GenerateOptions({
  /// How models are written.
  final Serializer serializer = Serializer.plain,

  /// How operations are named.
  final Naming naming = Naming.operationId,

  /// The prefix of the schema's own names (`ApiSchema`, `ApiServers`).
  final String name = 'Api',

  /// The import URI of client.dart from the output directory.
  final String client = 'client.dart',

  /// Read 3.0 `nullable: true` as "this schema or null".
  final bool looseNullable = false,

  /// Type optional nullable properties as `Omittable<T?>` (else `T?`).
  final bool omittable = true,

  /// The version named in the first line of each file (default: this
  /// package's).
  final String? version,

  /// Leave the version out of the first line of each file.
  final bool omitVersion = false,
});
