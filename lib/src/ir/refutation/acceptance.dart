/// Whether a schema admits a value, where its keywords decide it, and the
/// values a `not` that lists them leaves out.
library;

import '../../loader/document.dart';
import '../keyword_sets.dart';
import '../semantics_ir.dart';
import '../values.dart';
import 'schema_keywords.dart';

/// Decides whether schemas admit values.
final class Acceptance(
  /// Which keywords apply.
  final SchemaKeywords keywords, {

  /// Read 3.0 `nullable: true` as "this schema or null".
  required final bool looseNullable,
}) {
  OasVersion get _version => keywords.version;

  /// Whether the schema [s] admits [x]; `null` where it says what this
  /// cannot decide. Keywords of other kinds than [x]'s pass it. In 3.0,
  /// `nullable: true` adds `null` to `type`, or with `looseNullable` to the
  /// schema.
  bool? accepts(Map<String, Object?> s, Object? x) {
    final nullable = !_version.isJsonSchema && s['nullable'] == true;
    if (x == null && nullable && looseNullable) return true;
    for (final MapEntry(key: k, value: y) in s.entries) {
      if (!keywords.saysIn(s, k) || valueKeywords.contains(k)) continue;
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
        final counted = _passesCounts(k, y, x);
        if (counted != true) return counted;
      }
    }
    if (!admitting(s, _version)(x)) return false;
    // A pattern Dart cannot read decides nothing.
    final pattern = s['pattern'];
    return x is String &&
            pattern is String &&
            patternMatches(pattern, x) == null
        ? null
        : true;
  }

  /// Whether [x] passes keyword [k] (of value [y]) of the schema [m] at
  /// [here] where that applies schemas to its keys or items: `properties`,
  /// `patternProperties`, `additionalProperties`, `propertyNames`,
  /// `dependentSchemas`, `prefixItems`, `items`, `contains` (with its
  /// `minContains` and `maxContains`), `unevaluatedProperties` and
  /// `unevaluatedItems` (of what [_evaluated] leaves), each read by
  /// [acceptsAt]; `null` where one cannot be decided, a pattern Dart cannot
  /// read among them, and for any other keyword. A value of another kind
  /// passes them.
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
              'dependentSchemas' ||
              'unevaluatedProperties'
          when x is! Map<String, Object?>:
        return true;
      case 'prefixItems' || 'items' || 'contains' || 'unevaluatedItems'
          when x is! List<Object?>:
        return true;
      case 'unevaluatedProperties' || 'unevaluatedItems':
        final evaluated = _evaluated(here, x!, top: true);
        if (evaluated == null) return null;
        final at = here.child(k);
        return all([
          for (final part in _partsOf(x))
            if (!evaluated.contains(part))
              () => acceptsAt(
                at,
                x is List<Object?>
                    ? x[part as int]
                    : (x as Map<String, Object?>)[part],
              ),
        ]);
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

  /// The keys of the object [x], or the indexes of the array [x].
  static Iterable<Object> _partsOf(Object x) => x is Map<String, Object?>
      ? x.keys
      : Iterable.generate((x as List<Object?>).length);

  /// The keys or indexes of [x] ([_partsOf]) that the schema at [node], which
  /// admits it, evaluates: by its own keywords, but for an
  /// `unevaluatedProperties` or `unevaluatedItems` at [top], and by the
  /// schemas it applies that admit [x]. `null` where that is not decided.
  Set<Object>? _evaluated(Node node, Object x, {bool top = false}) {
    final here = keywords.document.enter(node);
    final m = here.map ?? const <String, Object?>{};
    final object = x is Map<String, Object?>;
    if (m.containsKey(object ? 'additionalProperties' : 'items') ||
        !top &&
            m.containsKey(
              object ? 'unevaluatedProperties' : 'unevaluatedItems',
            )) {
      return {..._partsOf(x)};
    }
    final out = <Object>{};
    final applied = [
      for (final target in keywords.document.targets(here)) target.node,
    ];
    for (final k in const ['allOf', 'anyOf', 'oneOf']) {
      for (var i = 0; i < (here.child(k).list?.length ?? 0); i++) {
        final member = here.child(k).child('$i');
        final a = acceptsAt(member, x);
        if (a == null) return null;
        if (a) applied.add(member);
      }
    }
    if (here.member('if') case final condition?) {
      final a = acceptsAt(condition, x);
      if (a == null) return null;
      if (a) applied.add(condition);
      if (here.member(a ? 'then' : 'else') case final side?) applied.add(side);
    }
    if (object) {
      final dependent = here.child('dependentSchemas');
      final patterns = here.child('patternProperties').map?.keys ?? const [];
      for (final key in x.keys) {
        if (dependent.member(key) case final schema?) applied.add(schema);
        if (here.child('properties').member(key) != null) out.add(key);
        for (final pattern in patterns) {
          final matches = patternMatches(pattern, key);
          if (matches == null) return null;
          if (matches) out.add(key);
        }
      }
    } else {
      final prefix = here.child('prefixItems').list?.length ?? 0;
      final contains = here.member('contains');
      for (final (i, item) in (x as List<Object?>).indexed) {
        final matches = contains != null ? acceptsAt(contains, item) : false;
        if (i >= prefix && matches == null) return null;
        if (i < prefix || matches!) out.add(i);
      }
    }
    for (final schema in applied) {
      final more = _evaluated(schema, x);
      if (more == null) return null;
      out.addAll(more);
    }
    return out;
  }

  /// Whether the schema at [node] admits [x], where its keywords decide it:
  /// those [accepts] reads, the schemas its `$ref` and `$dynamicRef` reach,
  /// its `allOf`, `anyOf` and `oneOf` members (of which two admitting [x]
  /// make `oneOf` reject it), its `not` and its `if` / `then` / `else`.
  /// `null` where one of them cannot be decided. None of them reaches the
  /// schema again: `Analyzer` reports a schema that does.
  bool? acceptsAt(Node node, Object? x) {
    if (x is! Map<String, Object?> && x is! List<Object?>) {
      return _acceptsAt(node, x);
    }
    // What a member evaluates of it asks again whether it admits it.
    final known = _accepted[x!] ??= {};
    final key = keywords.document.scopedKey(node);
    return known.containsKey(key)
        ? known[key]
        : known[key] = _acceptsAt(node, x);
  }

  /// What [acceptsAt] says of each object and array, by the schema's key.
  final Expando<Map<String, bool?>> _accepted = Expando();

  bool? _acceptsAt(Node node, Object? x) {
    final m = node.map;
    // true, and anything else read as a schema that admits every value.
    if (m == null) return node.value != false;
    if (x == null &&
        looseNullable &&
        !_version.isJsonSchema &&
        m['nullable'] == true) {
      return true;
    }
    final here = keywords.document.enter(node);
    final verdicts = [
      for (final target in keywords.document.targets(here))
        acceptsAt(target.node, x),
    ];
    if (keywords.readsSiblings(m)) {
      final own = <String, Object?>{};
      for (final MapEntry(key: k, value: y) in m.entries) {
        if (k == r'$ref' || k == r'$dynamicRef' || !keywords.saysIn(m, k)) {
          continue;
        }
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
        } else if (partKeywords.contains(k)) {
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

  /// Whether [x], an object or an array, passes keyword [k] of value [y]
  /// where it counts or names its keys or items: `required`,
  /// `minProperties`, `maxProperties`, `dependentRequired`, `minItems`,
  /// `maxItems`, `uniqueItems`, `minContains` and `maxContains` (which
  /// [acceptsAt] counts with `contains`; without it they ask nothing);
  /// `null` for any other keyword. A value that is not one JSON Schema
  /// defines asks nothing.
  static bool? _passesCounts(String k, Object? y, Object? x) {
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

  /// X for a schema that has no keyword but `not: X`; `null` for any other.
  Object? _notOnly(Object? s) {
    if (s is! Map<String, Object?>) return null;
    final keys = s.keys.where((k) => keywords.saysIn(s, k)).toList();
    return keys.length == 1 && keys.single == 'not' ? s['not'] : null;
  }

  /// The values the `not` of the schema at [node] leaves out where it lists
  /// values (`enum`, `const`), each with where it is: those it lists that
  /// its other keywords admit, where they decide each ([accepts]; `not: {
  /// const: a, type: string }`). `not: { not: { not: X } }` is `not: X`.
  /// `null` for any other `not`.
  List<(Object?, Node)>? notValues(Node node) {
    var notNode = node.child('not');
    var n = notNode.value;
    for (var x = _notOnly(_notOnly(n)); x != null; x = _notOnly(_notOnly(n))) {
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
}
