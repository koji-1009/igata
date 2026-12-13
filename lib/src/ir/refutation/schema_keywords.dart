/// Which keywords of a schema apply, in the document's version, and where
/// its references reach: what every reading of a schema's keywords starts
/// from.
library;

import '../../loader/document.dart';
import 'keyword_sets.dart';

/// Reads which keywords of a schema apply.
final class SchemaKeywords(
  /// The document.
  final Document document, {

  /// Read 3.0 `nullable: true` as "this schema or null".
  required final bool looseNullable,
}) {
  /// The document's version.
  OasVersion get version => document.version;

  /// Whether keyword [k] says something of the values a schema admits in
  /// this version: not an annotation, an identifier, a view or what content
  /// is, nor, in 3.0, a keyword a 3.0 Schema Object does not define, nor, in
  /// 3.1 and 3.2, 3.0's `nullable`.
  bool says(String k) {
    if (silentKeywords.contains(k) || k.startsWith('x-')) return false;
    if (k == 'nullable') return !version.isJsonSchema;
    return defines(k);
  }

  /// Whether keyword [k] of the schema [m] says something of the values it
  /// admits ([says]): an `if` without `then` and `else`, and a `then` or
  /// `else` without `if`, ask nothing ([lone]).
  bool saysIn(Map<String, Object?> m, String k) => says(k) && !lone(m, k);

  /// Whether a Schema Object of this version has keyword [k]: in 3.0, one
  /// it does not define is no keyword, which says nothing (kanagata's
  /// `NOT_IN_30`).
  bool defines(String k) =>
      version.isJsonSchema || !notIn30Keywords.contains(k);

  /// What the `$ref` and `$dynamicRef` of the schema at [here] reach (a
  /// `$dynamicRef` in 3.1 and 3.2, which have it).
  List<Located> targets(Node here) {
    final out = <Located>[];
    final ref = here.child(r'$ref').value;
    if (ref is String) out.add(document.locate(here, ref));
    final dynamicRef = here.child(r'$dynamicRef').value;
    if (version.isJsonSchema && dynamicRef is String) {
      var found = document.locate(here, dynamicRef);
      if (document.isDynamicAnchor(found.uri)) {
        final outer = document.dynamicTarget(found.fragment, here.scope);
        if (outer != null) found = document.locate(here, outer);
      }
      out.add(found);
    }
    return out;
  }

  /// Whether a schema's keywords apply: everywhere in 3.1 and 3.2, and in
  /// 3.0 where it has no `$ref`, next to which they are ignored.
  bool readsSiblings(Map<String, Object?> m) =>
      version.isJsonSchema || !m.containsKey(r'$ref');
}
