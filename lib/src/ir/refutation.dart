/// The values a schema does not admit, and those it admits, as its keywords
/// say them where igata can (`not`, `contains`): read from the keywords,
/// not from a schema's type, so a schema reached again on the way to it is
/// not said. Which keywords apply (`refutation/schema_keywords.dart`),
/// whether a schema admits a value (`refutation/acceptance.dart`) and what
/// it lists (`refutation/listing.dart`) are read apart; [Refuter] answers
/// for all of them.
library;

import '../loader/document.dart';
import 'refutation/acceptance.dart';
import 'refutation/listing.dart';
import 'refutation/schema_keywords.dart';
import 'semantics_ir.dart';
import 'value_sets.dart';
import 'values.dart';

export 'refutation/keyword_sets.dart' show arrayKeywords, lone, objectKeywords;

/// Reads what schemas do not admit.
final class Refuter(
  /// The document.
  final Document document, {

  /// Read 3.0 `nullable: true` as "this schema or null".
  required final bool looseNullable,
}) {
  late final SchemaKeywords _keywords = SchemaKeywords(
    document,
    looseNullable: looseNullable,
  );

  late final Acceptance _acceptance = Acceptance(_keywords);

  late final Listing _listing = Listing(_keywords);

  /// Whether keyword [k] says something of the values a schema admits
  /// ([SchemaKeywords.says]).
  bool says(String k) => _keywords.says(k);

  /// Whether keyword [k] of the schema [m] says something of the values it
  /// admits ([SchemaKeywords.saysIn]).
  bool saysIn(Map<String, Object?> m, String k) => _keywords.saysIn(m, k);

  /// Whether a Schema Object of this version has keyword [k]
  /// ([SchemaKeywords.defines]).
  bool defines(String k) => _keywords.defines(k);

  /// What the `$ref` and `$dynamicRef` of the schema at [here] reach
  /// ([SchemaKeywords.targets]).
  List<Located> targets(Node here) => _keywords.targets(here);

  /// Whether the schema [s] admits [x] ([Acceptance.accepts]).
  bool? accepts(Map<String, Object?> s, Object? x) => _acceptance.accepts(s, x);

  /// Whether the schema at [node] admits [x], where its keywords decide it
  /// ([Acceptance.acceptsAt]).
  bool? acceptsAt(Node node, Object? x) => _acceptance.acceptsAt(node, x);

  /// The values the `not` of the schema at [node] leaves out where it lists
  /// values ([Acceptance.notValues]).
  List<(Object?, Node)>? notValues(Node node) => _acceptance.notValues(node);

  /// The values the schema at [node] lists ([Listing.listed]).
  List<Object?>? listed(Node node) => _listing.listed(node);

  /// The kinds of value the schema at [node] admits at most
  /// ([Listing.kindsAtMost]).
  int kindsAtMost(Node node) => _listing.kindsAtMost(node);

  /// Whether the schema at [node] admits every value of [kind]
  /// ([Listing.admitsEveryOf]).
  bool admitsEveryOf(Node node, int kind) => _listing.admitsEveryOf(node, kind);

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
    return terms == null ? null : unionOfSets(terms);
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
    if (_keywords.readsSiblings(m)) {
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
        return otherKinds(x);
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
        return unlisted([x]);
      case 'enum' when x is List<Object?>:
        return unlisted(x);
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
        return unionOfSets(terms);
      case 'allOf' || 'anyOf' || 'oneOf' when x is List<Object?>:
        final holder = here.child(k);
        final members = [for (var i = 0; i < x.length; i++) holder.child('$i')];
        final each = <ValueSet>[];
        for (final member in members) {
          final t = refuted(member, parents, seen);
          if (t == null) return null;
          each.add(t);
        }
        if (k == 'allOf') return unionOfSets(each);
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
        return unionOfSets([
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
}
