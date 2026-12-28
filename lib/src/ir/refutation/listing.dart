/// What a schema lists of the values it admits, read from its keywords:
/// the values (`enum`, `const`, `boolean`), the kinds at most, and whether
/// it admits every value of a kind.
library;

import '../../loader/document.dart';
import '../analyzer/keywords.dart';
import '../keyword_sets.dart';
import '../semantics_ir.dart';
import '../value_sets.dart';
import 'schema_keywords.dart';

/// Reads what schemas list.
final class Listing(
  /// Which keywords apply.
  final SchemaKeywords keywords, {

  /// Read 3.0 `nullable: true` as "this schema or null".
  required final bool looseNullable,
}) {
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
    for (final target in keywords.document.targets(here)) {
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

  /// The values that an `enum` or `const` of the schema at [node] lists, or
  /// its keywords fix ([fixedValues]), with those of the schemas it refers
  /// to, of its `allOf`, `oneOf`, `anyOf`, `then` and `else`, and of X in
  /// `not: { not: X }`: also where it admits others, or not each of them.
  Set<Object?> mentioned(Node node) {
    final values = <Object?>{};
    final seen = <String>{};
    void visit(Node node) {
      final here = keywords.document.enter(node);
      final m = here.map;
      if (m == null || !seen.add(here.key)) return;
      for (final target in keywords.document.targets(here)) {
        visit(target.node);
      }
      if (m.containsKey('const')) values.add(m['const']);
      if (m['enum'] case final List<Object?> listed) values.addAll(listed);
      final fixed = fixedValues(here, m, Kind.ofType(m['type']), _version);
      values.addAll([for (final (v, _) in fixed ?? const []) v]);
      if (here.member('not')?.member('not') case final twice?) visit(twice);
      for (final key in const ['allOf', 'oneOf', 'anyOf']) {
        if (m[key] case final List<Object?> members) {
          for (var i = 0; i < members.length; i++) {
            visit(here.child(key).child('$i'));
          }
        }
      }
      for (final key in const ['then', 'else']) {
        if (m.containsKey(key)) visit(here.child(key));
      }
    }

    visit(node);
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
      (looseNullable ||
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
    for (final target in keywords.document.targets(here)) {
      kinds &= kindsAtMost(target.node);
    }
    final type = m['type'];
    if (type != null) kinds &= Kind.ofType(type);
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
  /// `null`), as its keywords say ([_admitsOf]).
  bool admitsEveryOf(Node node, int kind) =>
      _admitsOf(node, kind, const {}) == true;

  /// The kinds, but `null`, the schema at [node] admits every value of
  /// ([admitsEveryOf]), the integers and the other numbers apart.
  int wholeKinds(Node node) => const [
    Kind.object,
    Kind.array,
    Kind.string,
    Kind.integer,
    Kind.fraction,
    Kind.boolean,
  ].where((kind) => admitsEveryOf(node, kind)).fold(0, (a, b) => a | b);

  /// Whether the schema at [node] admits every value of [kind] or none;
  /// `null` where it admits some, or that is not told. The keywords of other
  /// kinds, and 3.0's `nullable`, ask nothing of it, one of its own kind may
  /// ask something; a `type` names the kind or not, an `enum` or `const` may
  /// list values of others alone, and what `allOf`, `anyOf`, `oneOf`, `not`,
  /// `if` and the references (each of [seen] is not followed again) say is
  /// told from what the schemas they apply do.
  bool? _admitsOf(Node node, int kind, Set<String> seen) {
    final m = node.map;
    if (m == null) return node.value != false;
    final here = keywords.document.enter(node);
    bool? at(Node n) => _admitsOf(n, kind, seen);
    final verdicts = <bool?>[
      for (final target in keywords.document.targets(here))
        seen.contains(target.key)
            ? null
            : _admitsOf(target.node, kind, {...seen, target.key}),
    ];
    if (keywords.readsSiblings(m)) {
      for (final MapEntry(key: k, value: x) in m.entries) {
        if (!keywords.saysIn(m, k) ||
            k == 'nullable' ||
            (objectKeywords.contains(k) && kind != Kind.object) ||
            (arrayKeywords.contains(k) && kind != Kind.array) ||
            (stringKeywords.contains(k) && kind != Kind.string) ||
            (numberKeywords.contains(k) && kind & Kind.number == 0)) {
          continue;
        }
        List<bool?> members(List<Object?> list) => [
          for (var i = 0; i < list.length; i++) at(here.child(k).child('$i')),
        ];
        switch (k) {
          case r'$ref' || r'$dynamicRef' || 'then' || 'else':
            break;
          case 'type':
            verdicts.add(
              Kind.ofType(x) & kind == 0
                  ? false
                  : otherKinds(x).within(kind).isEmpty
                  ? true
                  : null,
            );
          case 'const':
            verdicts.add(Kind.of(x) & kind == 0 ? false : null);
          case 'enum' when x is List<Object?>:
            verdicts.add(x.every((v) => Kind.of(v) & kind == 0) ? false : null);
          case 'allOf' when x is List<Object?>:
            verdicts.addAll(members(x));
          case 'anyOf' when x is List<Object?>:
            final each = members(x);
            verdicts.add(
              each.contains(true)
                  ? true
                  : each.contains(null)
                  ? null
                  : false,
            );
          case 'oneOf' when x is List<Object?>:
            final each = members(x);
            final whole = each.where((v) => v == true).length;
            verdicts.add(
              whole > 1
                  ? false
                  : each.contains(null)
                  ? null
                  : whole == 1,
            );
          case 'not':
            verdicts.add(switch (at(here.child('not'))) {
              null => null,
              final all => !all,
            });
          case 'if':
            bool? side(String k) => m.containsKey(k) ? at(here.child(k)) : true;
            verdicts.add(switch (at(here.child('if'))) {
              true => side('then'),
              false => side('else'),
              null => side('then') == side('else') ? side('then') : null,
            });
          default:
            verdicts.add(_anyInside(here, k, {}) ? true : null);
        }
      }
    }
    if (verdicts.contains(false)) return false;
    return verdicts.contains(null) ? null : true;
  }

  /// Whether keyword [k] of the schema at [node] is `properties` or `items`
  /// whose schemas ask nothing of any value ([_asksNothing]).
  bool _anyInside(Node node, String k, Set<String> seen) =>
      switch ((k, node.map![k])) {
        ('properties', final Map<String, Object?> properties) =>
          properties.keys.every(
            (key) => _asksNothing(node.child(k).child(key), seen),
          ),
        ('items', _) => _asksNothing(node.child(k), seen),
        _ => false,
      };

  /// Whether no keyword of the schema at [node], nor of those it refers to or
  /// has inside, asks anything of a value. One of [seen] is told where it was
  /// reached first.
  bool _asksNothing(Node node, Set<String> seen) {
    final m = node.map;
    if (m == null) return node.value == true;
    final here = keywords.document.enter(node);
    if (!seen.add(here.key)) return true;
    return keywords.document
            .targets(here)
            .every((target) => _asksNothing(target.node, seen)) &&
        (!keywords.readsSiblings(m) ||
            m.keys.every(
              (k) =>
                  k == r'$ref' ||
                  k == r'$dynamicRef' ||
                  !keywords.saysIn(m, k) ||
                  _anyInside(here, k, seen),
            ));
  }
}
