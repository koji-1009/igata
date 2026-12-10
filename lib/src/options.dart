/// How models are written.
enum Serializer {
  /// Plain Dart classes, no build step.
  plain('plain'),

  /// freezed classes, which give `==`, `hashCode`, `copyWith` and
  /// `toString`, over the same JSON codec (needs build_runner and freezed).
  freezed('freezed'),

  /// dart_mappable classes, which give `==`, `hashCode`, `copyWith` and
  /// `toString`, over the same JSON codec (needs build_runner and
  /// dart_mappable_builder).
  dartMappable('dart_mappable');

  const Serializer(this.cliName);

  /// The name used by the CLI and igata.yaml.
  final String cliName;

  /// The serializer named [name], or `null`.
  static Serializer? parse(String name) {
    for (final s in values) {
      if (s.cliName == name) return s;
    }
    return null;
  }
}

/// How operations are named.
enum Naming {
  /// By `operationId`, or by method and path without one.
  operationId('operation-id'),

  /// Always by method and path.
  methodPath('method-path');

  const Naming(this.cliName);

  /// The name used by the CLI and igata.yaml.
  final String cliName;

  /// The naming named [name], or `null`.
  static Naming? parse(String name) {
    for (final n in values) {
      if (n.cliName == name) return n;
    }
    return null;
  }
}

/// Options of [generate].
final class GenerateOptions {
  /// Creates options; every one has a default.
  const GenerateOptions({
    this.serializer = Serializer.plain,
    this.naming = Naming.operationId,
    this.name = 'Api',
    this.client = 'client.dart',
    this.looseNullable = false,
    this.omittable = true,
    this.version,
    this.omitVersion = false,
  });

  /// How models are written.
  final Serializer serializer;

  /// How operations are named.
  final Naming naming;

  /// The prefix of the schema's own names (`ApiSchema`, `ApiServers`).
  final String name;

  /// The import URI of client.dart from the output directory.
  final String client;

  /// Read 3.0 `nullable: true` as "this schema or null".
  final bool looseNullable;

  /// Type optional nullable properties as `Omittable<T?>` (else `T?`).
  final bool omittable;

  /// The version named in the first line of each file (default: this
  /// package's).
  final String? version;

  /// Leave the version out of the first line of each file.
  final bool omitVersion;
}
