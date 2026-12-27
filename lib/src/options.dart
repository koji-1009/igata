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

  /// Plain Dart classes that mix in equatable's `Equatable`, which gives
  /// `==`, `hashCode` and `toString` by their `props` (needs equatable, no
  /// build step).
  equatable('equatable');

  /// The serializer named [name], or `null`.
  static Serializer? parse(String name) {
    for (final s in values) {
      if (s.cliName == name) return s;
    }
    return null;
  }
}

/// Whether [name] is one [GenerateOptions.name] may be: a Dart type name in
/// PascalCase.
bool isTypeName(String name) => RegExp(r'^[A-Z][A-Za-z0-9]*$').hasMatch(name);

/// Options of [generate]; every one has a default.
final class const GenerateOptions({
  /// How models are written.
  final Serializer serializer = Serializer.plain,

  /// The prefix of the schema's own names (`ApiSchema`, `ApiServers`): a
  /// Dart type name in PascalCase.
  final String name = 'Api',

  /// The import URI of client.dart from the output directory.
  final String client = 'client.dart',

  /// Read 3.0 `nullable: true` as "this schema or null".
  final bool looseNullable = false,

  /// In 3.1 and 3.2, read `format: binary` as bytes, as 3.0 does (else it
  /// is a string, as OpenAPI 3.1 says).
  final bool binaryFormat = false,

  /// Declare only the types the operations reach (else every schema of
  /// `components.schemas` is declared). Names, warnings and notes are the
  /// same either way.
  final bool onlyUsed = false,

  /// The version named in the first line of each file (default: this
  /// package's).
  final String? version,
});
