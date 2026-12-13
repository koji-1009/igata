/// Which keywords of a schema apply, in the document's version: what every
/// reading of a schema's keywords starts from.
library;

import '../../loader/document.dart';
import '../keyword_sets.dart';

/// Reads which keywords of a schema apply.
final class SchemaKeywords(
  /// The document.
  final Document document,
) {
  /// The document's version.
  OasVersion get version => document.version;

  /// Whether keyword [k] says something of the values a schema admits in
  /// this version: not an annotation, an identifier, a view or what content
  /// is, nor, in 3.0, a keyword a 3.0 Schema Object does not define
  /// ([defines]), nor, in 3.1 and 3.2, 3.0's `nullable`.
  bool says(String k) {
    if (silentKeywords.contains(k) || k.startsWith('x-')) return false;
    if (k == 'nullable') return !version.isJsonSchema;
    return defines(version, k);
  }

  /// Whether keyword [k] of the schema [m] says something of the values it
  /// admits ([says]): an `if` without `then` and `else`, and a `then` or
  /// `else` without `if`, ask nothing ([lone]).
  bool saysIn(Map<String, Object?> m, String k) => says(k) && !lone(m, k);

  /// Whether a schema's keywords apply: everywhere in 3.1 and 3.2, and in
  /// 3.0 where it has no `$ref`, next to which they are ignored.
  bool readsSiblings(Map<String, Object?> m) =>
      version.isJsonSchema || !m.containsKey(r'$ref');
}
