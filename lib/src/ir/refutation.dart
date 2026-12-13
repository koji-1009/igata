/// The values a schema does not admit, and those it admits, as its keywords
/// say them where igata can (`not`, `contains`): read from the keywords,
/// not from a schema's type, so a schema reached again on the way to it is
/// not said.
library;

import '../loader/document.dart';
import 'semantics_ir.dart';
import 'value_sets.dart';
import 'values.dart';

/// Reads what schemas do not admit.
final class Refuter(
  /// The document.
  final Document document, {

  /// Read 3.0 `nullable: true` as "this schema or null".
  required final bool looseNullable,
}) {
  OasVersion get _version => document.version;

  /// Whether keyword [k] says something of the values a schema admits in
  /// this version: not an annotation, an identifier, a view or what content
  /// is, nor, in 3.0, a keyword a 3.0 Schema Object does not define, nor, in
  /// 3.1 and 3.2, 3.0's `nullable`.
  bool says(String k) {
    if (_silent.contains(k) || k.startsWith('x-')) return false;
    if (k == 'nullable') return !_version.isJsonSchema;
    return defines(k);
  }

  /// Whether keyword [k] of the schema [m] says something of the values it
  /// admits ([says]): an `if` without `then` and `else`, and a `then` or
  /// `else` without `if`, ask nothing ([lone]).
  bool saysIn(Map<String, Object?> m, String k) => says(k) && !lone(m, k);

  /// Whether [k] is an `if` without `then` and `else`, or a `then` or `else`
  /// without `if`, in the schema [m]: it asks nothing. An `if` evaluates
  /// for an `unevaluatedProperties` or `unevaluatedItems` beside it, which
  /// it asks something of then.
  static bool lone(Map<String, Object?> m, String k) => switch (k) {
    'if' =>
      !m.containsKey('then') &&
          !m.containsKey('else') &&
          !m.containsKey('unevaluatedProperties') &&
          !m.containsKey('unevaluatedItems'),
    'then' || 'else' => !m.containsKey('if'),
    _ => false,
  };

  /// Whether a Schema Object of this version has keyword [k]: in 3.0, one
  /// it does not define is no keyword, which says nothing (kanagata's
  /// `NOT_IN_30`).
  bool defines(String k) => _version.isJsonSchema || !_notIn30.contains(k);

  /// The values the schema at [node] does not admit, where igata can say
  /// them: every value for `false`, none for a schema without keywords, and
  /// otherwise what any of its keywords leaves: the other kinds for `type`,
  /// the objects without the key for a `required` of one, the shorter arrays
  /// for `minItems` and the longer for `maxItems`, what X admits for
  /// `not: X`, `null` and the booleans `const` / `enum` does not list (where
  /// it lists no other value), the objects with a property for `properties`
  /// whose schema admits none of its values, what one member leaves for
  /// `allOf`, what every member leaves for `anyOf`, and for `oneOf` that or
  /// what two members admit; what the schemas a `$ref` or `$dynamicRef`
  /// reaches leave. [parents] are the schemas that read the same value
  /// (those `not` is in), which declare the values of its properties.
  /// `null` where a keyword's are not said, and where no [ValueSet] says
  /// them together. [seen] are the references followed on the way to it,
  /// through every keyword read ([admitted] and the properties' too).
  ValueSet? refuted(
    Node node,
    List<Node> parents, [
    Set<String> seen = const {},
  ]) {
    final terms = refutedTerms(node, parents, seen);
    return terms == null ? null : _unionOf(terms);
  }

  /// What [refuted] says, as sets whose union it is, which say it where no
  /// one set does: a set for each property of `properties` and each key of
  /// `required`, so `{ properties: { a: { type: string }, b: { type:
  /// integer } } }` leaves the objects whose `a` is no string and those
  /// whose `b` is no integer. `null` where a keyword's are not said.
  List<ValueSet>? refutedTerms(
    Node node,
    List<Node> parents, [
    Set<String> seen = const {},
  ]) {
    final value = node.value;
    if (value == false) return [ValueSet.all];
    final m = node.map;
    // true, and anything else read as a schema that admits every value.
    if (m == null) return const [];
    final here = document.enter(node);
    final terms = <ValueSet>[];
    for (final target in targets(here)) {
      // One reached again on the way to it is not said.
      if (seen.contains(target.uri)) return null;
      final t = refutedTerms(target.node, parents, {...seen, target.uri});
      if (t == null) return null;
      terms.addAll(t);
    }
    if (_readsSiblings(m)) {
      for (final MapEntry(key: k, value: x) in m.entries) {
        if (!saysIn(m, k) || k == r'$ref' || k == r'$dynamicRef') continue;
        switch (k) {
          case 'properties' when x is Map<String, Object?>:
            for (final p in x.keys) {
              final t = _leaves(here, k, {p: x[p]}, parents, seen);
              if (t == null) return null;
              terms.add(t);
            }
          case 'required' when x is List<Object?>:
            for (final key in x.whereType<String>()) {
              terms.add(ValueSet(objects: Keys(const {}, {key})));
            }
          default:
            final t = _leaves(here, k, x, parents, seen);
            if (t == null) return null;
            terms.add(t);
        }
      }
    }
    return terms;
  }

  /// Whether the schema at [node] admits every value, as [refuted] says.
  bool admitsEvery(Node node) => refuted(node, const [])?.isEmpty ?? false;

  /// Whether the schema at [node] admits every value of [kind] (a kind but
  /// `null`): where none of its keywords asks anything of that kind
  /// (`required` of strings), but a `type` that names it, an `allOf` whose
  /// members admit every one, an `anyOf` one of whose members does, and so
  /// the schemas its references reach. `false` where one may ask something
  /// ([seen], the references followed on the way, are not read again).
  bool admitsEveryOf(Node node, int kind, [Set<String> seen = const {}]) {
    // `true` (a member reaching `false` admits nothing: it is no variant).
    final m = node.map ?? const <String, Object?>{};
    final here = document.enter(node);
    for (final target in targets(here)) {
      if (seen.contains(target.uri) ||
          !admitsEveryOf(target.node, kind, {...seen, target.uri})) {
        return false;
      }
    }
    if (!_readsSiblings(m)) return true;
    bool member(Object? x, int i, String k) =>
        admitsEveryOf(here.child(k).child('$i'), kind, seen);
    for (final MapEntry(key: k, value: x) in m.entries) {
      if (!saysIn(m, k) || k == r'$ref' || k == r'$dynamicRef') continue;
      // Keywords of other kinds, and 3.0's nullable, ask nothing of it.
      if (k == 'nullable' ||
          (objectKeywords.contains(k) && kind != Kind.object) ||
          (arrayKeywords.contains(k) && kind != Kind.array) ||
          (_stringKeywords.contains(k) && kind != Kind.string) ||
          (_numberKeywords.contains(k) && kind != Kind.number)) {
        continue;
      }
      final bool whole;
      switch (k) {
        case 'type':
          whole = _otherKinds(x).within(kind).isEmpty;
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

  /// What one keyword of a schema leaves (see [refuted]).
  ValueSet? _leaves(
    Node here,
    String k,
    Object? x,
    List<Node> parents,
    Set<String> seen,
  ) {
    switch (k) {
      case 'type':
        return _otherKinds(x);
      case 'minItems' || 'maxItems':
        // The arrays shorter or longer than it; a count that is none asks
        // nothing.
        final n = countOf(x);
        if (n != null && k == 'maxItems') {
          return ValueSet(arrays: Lengths(n + 1, null));
        }
        return n != null && n > 0
            ? ValueSet(arrays: Lengths(0, n - 1))
            : ValueSet.none;
      case 'not':
        return admitted(here.child('not'), parents, seen);
      case 'const':
        return _unlisted([x]);
      case 'enum' when x is List<Object?>:
        return _unlisted(x);
      case 'properties' when x is Map<String, Object?>:
        final holder = here.child('properties');
        final terms = <ValueSet>[];
        for (final p in x.keys) {
          final t = _rejected(holder.child(p), _declared(parents, p, {}), seen);
          if (t == null) return null;
          if (t.isEmpty) continue;
          // The objects with the property, of a value it rejects.
          terms.add(ValueSet(objects: Keys.of({p}, const {}, {p: t})));
        }
        return _unionOf(terms);
      case 'allOf' || 'anyOf' || 'oneOf' when x is List<Object?>:
        final holder = here.child(k);
        final members = [for (var i = 0; i < x.length; i++) holder.child('$i')];
        final each = <ValueSet>[];
        for (final member in members) {
          final t = refuted(member, parents, seen);
          if (t == null) return null;
          each.add(t);
        }
        if (k == 'allOf') return _unionOf(each);
        // A value fails anyOf where it fails every member, and oneOf there
        // too, or where two admit it.
        final none = each.fold(ValueSet.all, (a, b) => a.intersect(b));
        if (k == 'anyOf') return none;
        final admits = <ValueSet>[];
        for (final member in members) {
          final t = admitted(member, parents, seen);
          if (t == null) return null;
          admits.add(t);
        }
        return _unionOf([
          none,
          for (var i = 0; i < admits.length; i++)
            for (var j = i + 1; j < admits.length; j++)
              admits[i].intersect(admits[j]),
        ]);
    }
    return null;
  }

  /// The values a schema admits, where its keywords say them exactly: every
  /// value for one without keywords, none for `false`, and the values each
  /// of `type`, `required`, `enum`, `const`, `properties` (each of whose
  /// schemas says them so) and `not` (as [refuted] reads it, with [seen])
  /// admits. `null` for any other keyword.
  ValueSet? admitted(
    Node node,
    List<Node> parents, [
    Set<String> seen = const {},
  ]) {
    final value = node.value;
    if (value == false) return ValueSet.none;
    final m = node.map;
    if (m == null) return ValueSet.all;
    var out = ValueSet.all;
    for (final MapEntry(key: k, value: x) in m.entries) {
      if (!saysIn(m, k)) continue;
      final ValueSet? t;
      switch (k) {
        case 'properties' when x is Map<String, Object?>:
          final holder = document.enter(node).child('properties');
          final values = <String, ValueSet>{};
          for (final p in x.keys) {
            final a = admitted(holder.child(p), const [], seen);
            if (a == null) return null;
            values[p] = a;
          }
          // Values of the other kinds pass properties.
          t = ValueSet(
            kinds: Kind.all & ~Kind.object,
            objects: Keys.of(const {}, const {}, values),
          );
        case 'type':
          var kinds = 0;
          for (final n in x is List<Object?> ? x : [x]) {
            // A type JSON Schema does not have says nothing.
            kinds |= (n is String ? Kind.named(n) : null) ?? Kind.all;
          }
          t = ValueSet(kinds: kinds);
        case 'required' when x is List<Object?>:
          // Values of the other kinds pass required.
          t = ValueSet(
            kinds: Kind.all & ~Kind.object,
            objects: Keys(x.whereType<String>().toSet(), const {}),
          );
        case 'enum' when x is List<Object?>:
          t = ValueSet(values: x);
        case 'const':
          t = ValueSet(values: [x]);
        case 'not':
          t = refuted(document.enter(node).child('not'), parents, seen);
        default:
          t = null;
      }
      if (t == null) return null;
      out = out.intersect(t);
    }
    return out;
  }

  /// Whether the schema [s] admits [x]; `null` where it says what this
  /// cannot decide. Keywords of other kinds than [x]'s pass it. In 3.0,
  /// `nullable: true` adds `null` to `type`, or with [looseNullable] to the
  /// schema.
  bool? accepts(Map<String, Object?> s, Object? x) {
    final nullable = !_version.isJsonSchema && s['nullable'] == true;
    if (x == null && nullable && looseNullable) return true;
    for (final MapEntry(key: k, value: y) in s.entries) {
      if (!saysIn(s, k) || _valueKeywords.contains(k)) continue;
      if (objectKeywords.contains(k) && x is! Map<String, Object?>) continue;
      if (arrayKeywords.contains(k) && x is! List<Object?>) continue;
      // An OpenAPI field, which 3.1 and 3.2 do not have: it asks nothing
      // there.
      if (k == 'nullable') continue;
      if (k == 'type') {
        final named = y is List<Object?> ? y : [y];
        final typed = named.any(
          (n) => n is String && (Kind.named(n) ?? 0) & Kind.of(x) != 0,
        );
        if (!typed && !(x == null && nullable)) return false;
      } else if (k == 'const') {
        if (!jsonEquals(x, y)) return false;
      } else if (k == 'enum' && y is List<Object?>) {
        if (!y.any((w) => jsonEquals(x, w))) return false;
      } else if (k == 'not' && (y is bool || y is Map<String, Object?>)) {
        // What the schema of not admits it does not.
        final a = y is bool ? y : accepts(y as Map<String, Object?>, x);
        if (a == null) return null;
        if (a) return false;
      } else {
        final counted = _counts(k, y, x);
        if (counted != true) return counted;
      }
    }
    // A pattern Dart cannot read decides nothing.
    final pattern = s['pattern'];
    if (x is String &&
        pattern is String &&
        patternMatches(pattern, x) == null) {
      return null;
    }
    return admitting(s, _version)(x);
  }

  /// Whether [x], an object or an array, passes keyword [k] of value [y]
  /// where it counts or names its keys or items: `required`, `minProperties`,
  /// `maxProperties`, `dependentRequired`, `minItems`, `maxItems`,
  /// `uniqueItems`, `minContains` and `maxContains` (which [acceptsAt]
  /// counts with `contains`; without it they ask nothing); `null` for any
  /// other keyword. A value that is not one JSON Schema defines asks
  /// nothing.
  static bool? _counts(String k, Object? y, Object? x) {
    switch (k) {
      case 'required' when x is Map<String, Object?>:
        return y is! List<Object?> ||
            y.every((key) => key is! String || x.containsKey(key));
      case 'minProperties' when x is Map<String, Object?>:
        return x.length >= (countOf(y) ?? 0);
      case 'maxProperties' when x is Map<String, Object?>:
        final max = countOf(y);
        return max == null || x.length <= max;
      case 'dependentRequired' when x is Map<String, Object?>:
        return y is! Map<String, Object?> ||
            y.entries.every(
              (e) =>
                  !x.containsKey(e.key) ||
                  e.value is! List<Object?> ||
                  (e.value as List<Object?>).every(
                    (n) => n is! String || x.containsKey(n),
                  ),
            );
      case 'minItems' when x is List<Object?>:
        return x.length >= (countOf(y) ?? 0);
      case 'maxItems' when x is List<Object?>:
        final max = countOf(y);
        return max == null || x.length <= max;
      case 'uniqueItems' when x is List<Object?>:
        if (y != true) return true;
        for (var i = 0; i < x.length; i++) {
          for (var j = i + 1; j < x.length; j++) {
            if (jsonEquals(x[i], x[j])) return false;
          }
        }
        return true;
      case 'minContains' || 'maxContains' when x is List<Object?>:
        return true;
    }
    return null;
  }

  /// Whether [x] passes keyword [k] (of value [y]) of the schema [m] at
  /// [here] where that applies schemas to its keys or items: `properties`,
  /// `patternProperties`, `additionalProperties`, `propertyNames`,
  /// `dependentSchemas`, `prefixItems`, `items` and `contains` (with its
  /// `minContains` and `maxContains`), each read by [acceptsAt]; `null`
  /// where one cannot be decided, a pattern Dart cannot read among them,
  /// and for any other keyword. A value of another kind passes them.
  bool? _acceptsParts(
    Node here,
    Map<String, Object?> m,
    String k,
    Object? y,
    Object? x,
  ) {
    bool? all(Iterable<bool? Function()> checks) {
      var undecided = false;
      for (final check in checks) {
        final a = check();
        if (a == false) return false;
        if (a == null) undecided = true;
      }
      return undecided ? null : true;
    }

    switch (k) {
      case 'properties' ||
              'patternProperties' ||
              'additionalProperties' ||
              'propertyNames' ||
              'dependentSchemas'
          when x is! Map<String, Object?>:
        return true;
      case 'prefixItems' || 'items' || 'contains' when x is! List<Object?>:
        return true;
      case 'properties' when y is Map<String, Object?>:
        final holder = here.child('properties');
        return all([
          for (final key in y.keys)
            if ((x as Map<String, Object?>).containsKey(key))
              () => acceptsAt(holder.child(key), x[key]),
        ]);
      case 'patternProperties' when y is Map<String, Object?>:
        final holder = here.child('patternProperties');
        final object = x as Map<String, Object?>;
        return all([
          for (final pattern in y.keys)
            for (final key in object.keys)
              () => switch (patternMatches(pattern, key)) {
                null => null,
                false => true,
                true => acceptsAt(holder.child(pattern), object[key]),
              },
        ]);
      case 'additionalProperties':
        final object = x as Map<String, Object?>;
        final declared = m['properties'];
        final patterns = m['patternProperties'];
        final others = <String>[];
        for (final key in object.keys) {
          if (declared is Map<String, Object?> && declared.containsKey(key)) {
            continue;
          }
          if (patterns is Map<String, Object?>) {
            final matched = [
              for (final p in patterns.keys) patternMatches(p, key),
            ];
            if (matched.contains(null)) return null;
            if (matched.contains(true)) continue;
          }
          others.add(key);
        }
        final at = here.child('additionalProperties');
        return all([
          for (final key in others) () => acceptsAt(at, object[key]),
        ]);
      case 'propertyNames':
        final at = here.child('propertyNames');
        return all([
          for (final key in (x as Map<String, Object?>).keys)
            () => acceptsAt(at, key),
        ]);
      case 'dependentSchemas' when y is Map<String, Object?>:
        final holder = here.child('dependentSchemas');
        return all([
          for (final key in y.keys)
            if ((x as Map<String, Object?>).containsKey(key))
              () => acceptsAt(holder.child(key), x),
        ]);
      case 'prefixItems' when y is List<Object?>:
        final holder = here.child('prefixItems');
        final items = x as List<Object?>;
        return all([
          for (var i = 0; i < y.length && i < items.length; i++)
            () => acceptsAt(holder.child('$i'), items[i]),
        ]);
      case 'items':
        final items = x as List<Object?>;
        final prefix = m['prefixItems'];
        final from = _version.isJsonSchema && prefix is List<Object?>
            ? prefix.length
            : 0;
        final at = here.child('items');
        return all([
          for (var i = from; i < items.length; i++)
            () => acceptsAt(at, items[i]),
        ]);
      case 'contains':
        final at = here.child('contains');
        var matching = 0;
        for (final item in x as List<Object?>) {
          final a = acceptsAt(at, item);
          if (a == null) return null;
          if (a) matching++;
        }
        final max = countOf(m['maxContains']);
        return matching >= (countOf(m['minContains']) ?? 1) &&
            (max == null || matching <= max);
    }
    return null;
  }

  /// Whether the schema at [node] admits [x], where its keywords decide it:
  /// those [accepts] reads, the schemas its `$ref` and `$dynamicRef` reach,
  /// its `allOf`, `anyOf` and `oneOf` members (of which two admitting [x]
  /// make `oneOf` reject it), its `not` and its `if` / `then` / `else`.
  /// `null` where one of them cannot be decided. None of them reaches the
  /// schema again: `Analyzer` reports a schema that does.
  bool? acceptsAt(Node node, Object? x) {
    final m = node.map;
    // true, and anything else read as a schema that admits every value.
    if (m == null) return node.value != false;
    if (x == null &&
        looseNullable &&
        !_version.isJsonSchema &&
        m['nullable'] == true) {
      return true;
    }
    final here = document.enter(node);
    final verdicts = [
      for (final target in targets(here)) acceptsAt(target.node, x),
    ];
    if (_readsSiblings(m)) {
      final own = <String, Object?>{};
      for (final MapEntry(key: k, value: y) in m.entries) {
        if (k == r'$ref' || k == r'$dynamicRef' || !saysIn(m, k)) continue;
        if ((k == 'allOf' || k == 'anyOf' || k == 'oneOf') &&
            y is List<Object?>) {
          final holder = here.child(k);
          final each = [
            for (var i = 0; i < y.length; i++) acceptsAt(holder.child('$i'), x),
          ];
          final admitting = each.where((a) => a == true).length;
          verdicts.add(switch (k) {
            'allOf' when each.contains(false) => false,
            'anyOf' when admitting > 0 => true,
            'oneOf' when admitting > 1 => false,
            _ when each.contains(null) => null,
            'allOf' => true,
            _ => admitting > 0,
          });
        } else if (k == 'not') {
          final a = acceptsAt(here.child('not'), x);
          verdicts.add(a == null ? null : !a);
        } else if (k == 'if') {
          final a = acceptsAt(here.child('if'), x);
          final branch = a == null ? null : (a ? 'then' : 'else');
          verdicts.add(switch (branch) {
            null => null,
            _ when m.containsKey(branch) => acceptsAt(here.child(branch), x),
            _ => true,
          });
        } else if (_parts.contains(k)) {
          verdicts.add(_acceptsParts(here, m, k, y, x));
        } else if (k != 'then' && k != 'else') {
          own[k] = y;
        }
      }
      verdicts.add(accepts(own, x));
    }
    if (verdicts.contains(false)) return false;
    return verdicts.contains(null) ? null : true;
  }

  /// The values the schema at [node] lists (`enum`, `const`, a `type` of
  /// `boolean` and `null` only), through its `$ref` and `$dynamicRef`, or
  /// those its `oneOf` / `anyOf` members all list together: a list every
  /// value it admits is in. `null` where it lists none.
  List<Object?>? listed(Node node) {
    final m = node.map;
    if (m == null) return null;
    final here = document.enter(node);
    List<Object?>? values;
    for (final target in targets(here)) {
      values = listed(target.node);
      if (values != null) break;
    }
    if (values == null && _readsSiblings(m)) {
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
  /// siblings 3.0 ignores), or anywhere with [looseNullable].
  bool _nullAdded(Map<String, Object?> s) =>
      !_version.isJsonSchema &&
      s['nullable'] == true &&
      (looseNullable ||
          (s.containsKey('type') &&
              !s.containsKey('enum') &&
              !s.containsKey(r'$ref')));

  /// The values a property's schema rejects among those it can be
  /// ([values], where the schemas around list them); [seen] as [refuted]
  /// has them.
  ValueSet? _rejected(Node node, List<Object?>? values, Set<String> seen) {
    if (node.value == false) return ValueSet.all;
    final s = node.map;
    if (s == null) return ValueSet.none;
    if (!s.keys.any((k) => saysIn(s, k))) return ValueSet.none;
    if (values != null) {
      final verdicts = [for (final x in values) accepts(s, x)];
      if (!verdicts.contains(null)) {
        return ValueSet(
          values: [
            for (var i = 0; i < values.length; i++)
              if (verdicts[i] == false) values[i],
          ],
        );
      }
    }
    return refuted(node, const [], seen);
  }

  /// The values a property can have, where the [schemas] say a list of them
  /// ([listed]): in these schemas, the `$ref`s they have and their `allOf`
  /// members. `null` where none does.
  List<Object?>? _declared(List<Node> schemas, String key, Set<String> seen) {
    List<Object?>? out;
    void meet(List<Object?>? values) {
      if (values == null) return;
      final known = out;
      out = known == null
          ? values
          : [
              for (final x in known)
                if (values.any((y) => jsonEquals(x, y))) x,
            ];
    }

    for (final s in schemas) {
      final here = document.enter(s);
      if (here.child('properties').member(key) case final property?) {
        meet(listed(property));
      }
      final allOf = here.child('allOf');
      if (allOf.list case final members?) {
        meet(
          _declared(
            [for (var i = 0; i < members.length; i++) allOf.child('$i')],
            key,
            seen,
          ),
        );
      }
      for (final target in targets(here)) {
        if (seen.add(target.uri)) meet(_declared([target.node], key, seen));
      }
    }
    return out;
  }

  /// What the `$ref` and `$dynamicRef` of the schema at [here] reach (a
  /// `$dynamicRef` in 3.1 and 3.2, which have it).
  List<Located> targets(Node here) {
    final out = <Located>[];
    final ref = here.child(r'$ref').value;
    if (ref is String) out.add(document.locate(here, ref));
    final dynamicRef = here.child(r'$dynamicRef').value;
    if (_version.isJsonSchema && dynamicRef is String) {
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
  bool _readsSiblings(Map<String, Object?> m) =>
      _version.isJsonSchema || !m.containsKey(r'$ref');

  /// X for a schema that has no keyword but `not: X`; `null` for any other.
  Object? notOnly(Object? s) {
    if (s is! Map<String, Object?>) return null;
    final keys = s.keys.where((k) => saysIn(s, k)).toList();
    return keys.length == 1 && keys.single == 'not' ? s['not'] : null;
  }

  /// The kinds of value the schema at [node] admits at most, as its `type`,
  /// `const` and `enum` say, with those of the schemas its references and
  /// `allOf` reach, and of its `anyOf` / `oneOf` members together; read
  /// from the document alone. Read for keywords 3.1 and 3.2 alone have
  /// (`if`, `contains`, `unevaluatedItems`), where those beside `$ref`
  /// apply too.
  int kindsAtMost(Node node) {
    final value = node.value;
    if (value == false) return 0;
    final here = document.enter(node);
    final m = here.map;
    if (m == null) return Kind.all;
    var kinds = Kind.all;
    for (final target in targets(here)) {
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

  /// The values the `not` of the schema at [node] leaves out where it lists
  /// values (`enum`, `const`), each with where it is: those it lists that
  /// its other keywords admit, where they decide each ([accepts]; `not: {
  /// const: a, type: string }`). `not: { not: { not: X } }` is `not: X`.
  /// `null` for any other `not` (kanagata's `excluded`).
  List<(Object?, Node)>? notValues(Node node) {
    var notNode = node.child('not');
    var n = notNode.value;
    for (var x = notOnly(notOnly(n)); x != null; x = notOnly(notOnly(n))) {
      notNode = notNode.child('not').child('not');
      n = x;
    }
    if (n is! Map<String, Object?>) return null;
    final List<(Object?, Node)> values;
    final listed = n['enum'];
    if (_version.isJsonSchema && n.containsKey('const')) {
      values = [(n['const'], notNode.child('const'))];
    } else if (listed is List<Object?>) {
      values = [
        for (var i = 0; i < listed.length; i++)
          (listed[i], notNode.child('enum').child('$i')),
      ];
    } else {
      return null;
    }
    final out = <(Object?, Node)>[];
    for (final (x, at) in values) {
      final accepted = accepts(n, x);
      if (accepted == null) return null;
      if (accepted) out.add((x, at));
    }
    return out;
  }

  /// The union of [sets]; `null` where no set says it.
  static ValueSet? _unionOf(Iterable<ValueSet> sets) {
    ValueSet? out = ValueSet.none;
    for (final s in sets) {
      out = out!.union(s);
      if (out == null) return null;
    }
    return out;
  }

  /// The values of the kinds `type` does not name: none where it names one
  /// JSON Schema does not have, which says nothing.
  static ValueSet _otherKinds(Object? type) {
    var kinds = 0;
    for (final t in type is List<Object?> ? type : [type]) {
      final named = t is String ? Kind.named(t) : null;
      if (named == null) return ValueSet.none;
      kinds |= named;
    }
    return ValueSet(kinds: Kind.all & ~kinds);
  }

  /// The values a list of them leaves, where they are `null` and booleans:
  /// those of the other kinds, and of these the ones not listed. `null`
  /// where a value is of another kind, which no set leaves out of its kind.
  static ValueSet? _unlisted(List<Object?> values) {
    if (!values.every((x) => x == null || x is bool)) return null;
    return ValueSet(
      kinds: Kind.all & ~Kind.boolean & ~(values.contains(null) ? Kind.nul : 0),
      values: [
        if (!values.contains(true)) true,
        if (!values.contains(false)) false,
      ],
    );
  }
}

/// The keywords that say nothing of the values a schema admits:
/// annotations, identifiers, views, what content is, `discriminator`.
const _silent = {
  'title',
  'description',
  r'$comment',
  'default',
  'example',
  'examples',
  'deprecated',
  'externalDocs',
  'xml',
  'format',
  'readOnly',
  'writeOnly',
  r'$id',
  r'$anchor',
  r'$dynamicAnchor',
  r'$schema',
  r'$defs',
  'definitions',
  'discriminator',
  'contentEncoding',
  'contentMediaType',
  'contentSchema',
};

/// The keywords igata reads that a 3.0 Schema Object does not define: in a
/// 3.0 document they say nothing.
const _notIn30 = {
  'const',
  'dependentRequired',
  'minContains',
  'maxContains',
  r'$dynamicRef',
  'if',
  'then',
  'else',
  'dependentSchemas',
  'patternProperties',
  'unevaluatedProperties',
  'propertyNames',
  'prefixItems',
  'unevaluatedItems',
  'contains',
  r'$id',
  r'$anchor',
  r'$dynamicAnchor',
  r'$schema',
  r'$defs',
  'definitions',
  'contentMediaType',
  'contentEncoding',
  'contentSchema',
};

/// The keywords that apply schemas to an object's keys or values or to an
/// array's items, which [Refuter.acceptsAt] reads (`Refuter._acceptsParts`).
const _parts = {
  'properties',
  'patternProperties',
  'additionalProperties',
  'propertyNames',
  'dependentSchemas',
  'prefixItems',
  'items',
  'contains',
};

/// The keywords on strings and on numbers.
const _valueKeywords = {
  'pattern',
  'minLength',
  'maxLength',
  'minimum',
  'maximum',
  'exclusiveMinimum',
  'exclusiveMaximum',
  'multipleOf',
};

/// The keywords on strings only.
const _stringKeywords = {'pattern', 'minLength', 'maxLength'};

/// The keywords on numbers only.
const _numberKeywords = {
  'minimum',
  'maximum',
  'exclusiveMinimum',
  'exclusiveMaximum',
  'multipleOf',
};

/// The keywords on objects only: values of other kinds pass them.
const objectKeywords = {
  'required',
  'dependentRequired',
  'minProperties',
  'maxProperties',
  'dependentSchemas',
  'properties',
  'patternProperties',
  'additionalProperties',
  'unevaluatedProperties',
  'propertyNames',
};

/// The keywords on arrays only: values of other kinds pass them.
const arrayKeywords = {
  'minItems',
  'maxItems',
  'minContains',
  'maxContains',
  'uniqueItems',
  'items',
  'prefixItems',
  'unevaluatedItems',
  'contains',
};
