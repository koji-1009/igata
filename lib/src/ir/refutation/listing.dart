/// What a schema lists of the values it admits, read from its keywords:
/// the values (`enum`, `const`, `boolean`), the kinds at most, and whether
/// it admits every value of a kind.
library;

import '../../loader/document.dart';
import '../semantics_ir.dart';
import '../value_sets.dart';
import 'keyword_sets.dart';
import 'schema_keywords.dart';

/// Reads what schemas list.
final class Listing(
  /// Which keywords apply.
  final SchemaKeywords keywords,
) {
  OasVersion get _version => keywords.version;

  /// The values the schema at [node] lists (`enum`, `const`, a `type` of
  /// `boolean` and `null` only), through its `$ref` and `$dynamicRef`, or
  /// those its `oneOf` / `anyOf` members all list together: a list every
  /// value it admits is in. `null` where it lists none.
  List<Object?>? listed(Node node) {
    final m = node.map;
    if (m == null) return null;
    final here = keywords.document.enter(node);
    List<Object?>? values;
    for (final target in keywords.targets(here)) {
      values = listed(target.node);
      if (values != null) break;
    }
    if (values == null && keywords.readsSiblings(m)) {
      values = _ownValues(m);
      if (values == null) {
        for (final key in const ['oneOf', 'anyOf']) {
          final members = m[key];
          if (members is! List<Object?>) continue;
          final holder = here.child(key);
          final each = <Object?>[];
          var all = true;
          for (var i = 0; i < members.length; i++) {
            final v = listed(holder.child('$i'));
            if (v == null) {
              all = false;
              break;
            }
            each.addAll(v);
          }
          if (all) {
            values = each;
            break;
          }
        }
      }
    }
    if (values != null && _nullAdded(m) && !values.contains(null)) {
      values = [...values, null];
    }
    return values;
  }

  /// The values a schema itself lists.
  List<Object?>? _ownValues(Map<String, Object?> s) {
    if (_version.isJsonSchema && s.containsKey('const')) return [s['const']];
    final e = s['enum'];
    if (e is List<Object?>) return e;
    final t = s['type'];
    final named = t is List<Object?> ? t : [t];
    if (!named.every((n) => n == 'boolean' || n == 'null')) return null;
    return [
      for (final n in named) ...(n == 'boolean' ? const [true, false] : [null]),
    ];
  }

  /// Whether 3.0's `nullable: true` admits `null` beside the values a schema
  /// lists: next to `type` without `enum` (and not next to `$ref`, whose
  /// siblings 3.0 ignores), or anywhere with `looseNullable`.
  bool _nullAdded(Map<String, Object?> s) =>
      !_version.isJsonSchema &&
      s['nullable'] == true &&
      (keywords.looseNullable ||
          (s.containsKey('type') &&
              !s.containsKey('enum') &&
              !s.containsKey(r'$ref')));

  /// The kinds of value the schema at [node] admits at most, as its `type`,
  /// `const` and `enum` say, with those of the schemas its references and
  /// `allOf` reach, and of its `anyOf` / `oneOf` members together; read
  /// from the document alone. Read for keywords 3.1 and 3.2 alone have
  /// (`if`, `contains`, `unevaluatedItems`), where those beside `$ref`
  /// apply too.
  int kindsAtMost(Node node) {
    final value = node.value;
    if (value == false) return 0;
    final here = keywords.document.enter(node);
    final m = here.map;
    if (m == null) return Kind.all;
    var kinds = Kind.all;
    for (final target in keywords.targets(here)) {
      kinds &= kindsAtMost(target.node);
    }
    final type = m['type'];
    if (type != null) {
      var k = 0;
      for (final t in type is List<Object?> ? type : [type]) {
        k |= (t is String ? Kind.named(t) : null) ?? Kind.all;
      }
      kinds &= k;
    }
    if (m.containsKey('const')) kinds &= Kind.of(m['const']);
    if (m['enum'] case final List<Object?> values) {
      var k = 0;
      for (final v in values) {
        k |= Kind.of(v);
      }
      kinds &= k;
    }
    if (m['allOf'] case final List<Object?> members) {
      for (var i = 0; i < members.length; i++) {
        kinds &= kindsAtMost(here.child('allOf').child('$i'));
      }
    }
    for (final key in const ['anyOf', 'oneOf']) {
      if (m[key] case final List<Object?> members) {
        var k = 0;
        for (var i = 0; i < members.length; i++) {
          k |= kindsAtMost(here.child(key).child('$i'));
        }
        kinds &= k;
      }
    }
    return kinds;
  }

  /// Whether the schema at [node] admits every value of [kind] (a kind but
  /// `null`): where none of its keywords asks anything of that kind
  /// (`required` of strings), but a `type` that names it, an `allOf` whose
  /// members admit every one, an `anyOf` one of whose members does, and so
  /// the schemas its references reach. `false` where one may ask something
  /// ([seen], the references followed on the way, are not read again).
  bool admitsEveryOf(Node node, int kind, [Set<String> seen = const {}]) {
    // `true` (a member reaching `false` admits nothing: it is no variant).
    final m = node.map ?? const <String, Object?>{};
    final here = keywords.document.enter(node);
    for (final target in keywords.targets(here)) {
      if (seen.contains(target.uri) ||
          !admitsEveryOf(target.node, kind, {...seen, target.uri})) {
        return false;
      }
    }
    if (!keywords.readsSiblings(m)) return true;
    bool member(Object? x, int i, String k) =>
        admitsEveryOf(here.child(k).child('$i'), kind, seen);
    for (final MapEntry(key: k, value: x) in m.entries) {
      if (!keywords.saysIn(m, k) || k == r'$ref' || k == r'$dynamicRef') {
        continue;
      }
      // Keywords of other kinds, and 3.0's nullable, ask nothing of it.
      if (k == 'nullable' ||
          (objectKeywords.contains(k) && kind != Kind.object) ||
          (arrayKeywords.contains(k) && kind != Kind.array) ||
          (stringKeywords.contains(k) && kind != Kind.string) ||
          (numberKeywords.contains(k) && kind != Kind.number)) {
        continue;
      }
      final bool whole;
      switch (k) {
        case 'type':
          whole = otherKinds(x).within(kind).isEmpty;
        case 'allOf' when x is List<Object?>:
          whole = [for (var i = 0; i < x.length; i++) i]
              .every((i) => member(x[i], i, k));
        case 'anyOf' when x is List<Object?>:
          whole = [for (var i = 0; i < x.length; i++) i]
              .any((i) => member(x[i], i, k));
        default:
          whole = false;
      }
      if (!whole) return false;
    }
    return true;
  }
}
