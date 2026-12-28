/// The keys of the objects a schema admits, as their Dart types say them:
/// those each view keeps, those a `propertyNames` admits, and the keys the
/// patterns tell apart. Read from what the analyzer reads.
library;

import '../../loader/document.dart';
import '../analyzer.dart';
import '../patterns.dart';
import '../semantics_ir.dart';
import 'view.dart';

/// Reads the keys of objects.
final class ObjectKeys(
  /// The analyzer.
  final Analyzer analyzer,
) {
  /// The keys of the object [info] admits in [view]: its properties, those
  /// schemas that are not read declare ([ObjectFacet.conditional]), where a
  /// class would drop them, and keys it requires without a property.
  List<String> inView(Info info, View view) {
    final object = info.object!;
    final forbidden = forbiddenOf(info);
    final keys = <String>[];
    for (final entry in object.properties.entries) {
      if (forbidden.contains(entry.key)) continue;
      final p = analyzer.propertyInfo(entry.value);
      if (omits(object, entry.key, p, view)) continue;
      keys.add(entry.key);
    }
    // A map, and a class with the other keys, hold them already.
    if ((keys.isNotEmpty || object.required.isNotEmpty) && !object.saysOthers) {
      for (final key in object.conditionalKeys) {
        if (!object.properties.containsKey(key) &&
            !object.required.contains(key) &&
            !forbidden.contains(key)) {
          keys.add(key);
        }
      }
    }
    for (final key in object.required) {
      if (!object.properties.containsKey(key)) keys.add(key);
    }
    return keys;
  }

  /// Whether [view] leaves out property [key] of [info]'s objects.
  bool leftOut(Info info, String key, View view) {
    final object = info.object;
    final property = object?.properties[key];
    if (property == null) return false;
    return omits(object!, key, analyzer.propertyInfo(property), view);
  }

  /// Whether [view] leaves out the property [key] of [object], whose schema
  /// is [p]: a `readOnly` one what is sent, a `writeOnly` one what is
  /// received. In 3.1 and 3.2, where they are annotations, not one [object]
  /// requires, which every object has, whichever way it goes.
  bool omits(ObjectFacet object, String key, Info p, View view) =>
      (view == View.write ? p.readOnly : p.writeOnly) &&
      !(analyzer.document.version.isJsonSchema &&
          object.required.contains(key));

  /// Keys no object of [info], which has an object facet, has: those
  /// [ObjectFacet.forbidden] names, and the properties it does not require
  /// that admit no value.
  Set<String> forbiddenOf(Info info) {
    final object = info.object!;
    return {
      ...object.forbidden,
      for (final entry in object.properties.entries)
        if (!object.required.contains(entry.key) &&
            analyzer.propertyInfo(entry.value).isNever)
          entry.key,
    };
  }

  /// [object] with what its `propertyNames` says of keys: closed to the
  /// keys they list (`listed`, those without a property among them), and
  /// without those they leave out of any string; `null` where no object
  /// meets it (a key it requires is none of those).
  ({ObjectFacet object, List<String> listed})? named(ObjectFacet object) {
    if (object.names.isEmpty) return (object: object, listed: const []);
    List<String>? only;
    final out = <String>{};
    for (final node in object.names) {
      final left = _namesLeftOut(node.value);
      if (left != null) {
        out.addAll(left);
        continue;
      }
      final keys = _keysAdmitted(node);
      if (keys == null) {
        // The keys it declares or requires that it rejects are none.
        for (final key in {
          ...object.properties.keys,
          ...object.conditionalKeys,
          ...object.required,
        }) {
          if (analyzer.refuter.acceptance.acceptsAt(node, key) == false) {
            out.add(key);
          }
        }
        continue;
      }
      only = only == null
          ? keys
          : [
              for (final k in only)
                if (keys.contains(k)) k,
            ];
    }
    if (out.any(object.required.contains)) return null;
    if (only == null) {
      return (object: object.forbidding(out), listed: const []);
    }
    final allowed = {
      for (final k in only)
        if (!out.contains(k) && (!object.closed || object.allowed!.contains(k)))
          k,
    };
    if (!allowed.containsAll(object.required)) return null;
    return (
      object: ObjectFacet(
        properties: {
          for (final MapEntry(:key, :value) in object.properties.entries)
            if (allowed.contains(key)) key: value,
        },
        required: object.required,
        closed: true,
        allowed: allowed,
        patterns: object.patterns,
        hasPropertiesKeyword: object.hasPropertiesKeyword,
        additional: object.additional,
        forbidden: object.forbidden,
        minProperties: object.minProperties,
        minPropertiesAt: object.minPropertiesAt,
        maxProperties: object.maxProperties,
        maxPropertiesAt: object.maxPropertiesAt,
        conditional: object.conditional,
      ),
      listed: [
        for (final k in only)
          if (allowed.contains(k)) k,
      ],
    );
  }

  /// The keys a `propertyNames` of any string but some leaves out:
  /// `{ not: { enum: [id, type] } }` or `{ not: { const: id } }`, with
  /// `type: string` at most beside it. `null` for any other.
  List<String>? _namesLeftOut(Object? names) {
    if (names is! Map<String, Object?>) return null;
    final keywords = analyzer.refuter.keywords;
    final keys = names.keys.where((k) => keywords.saysIn(names, k)).toList();
    final n = names['not'];
    if (!keys.contains('not') ||
        !keys.every((k) => k == 'not' || k == 'type') ||
        (keys.contains('type') && names['type'] != 'string') ||
        n is! Map<String, Object?>) {
      return null;
    }
    final asked = n.keys.where((k) => keywords.saysIn(n, k)).toList();
    if (asked.length != 1) return null;
    final listed = switch (asked.single) {
      'const' => [n['const']],
      'enum' => n['enum'],
      _ => null,
    };
    if (listed is! List<Object?> || !listed.every((x) => x is String)) {
      return null;
    }
    return listed.cast<String>();
  }

  /// Settles the warnings of what the `propertyNames` of [object] ignore
  /// (`Analyzer.settleNames`), but of those read as keys alone.
  void settleNames(ObjectFacet object) {
    for (final node in object.names) {
      if (_namesLeftOut(node.value) == null && _patternKeys(node) == null) {
        analyzer.settleNames(node, object.allowed);
      }
    }
  }

  /// Warns of the `propertyNames` of the objects of [info] that [warnNames]
  /// warns of, where [info] is of a reference's type, which does not lower
  /// them: of a union, of those of its variants too. Not where it lists its
  /// values, of which each is decided by its keys.
  void warnNamesOf(Info info) {
    for (final v in info.union?.variants ?? const <Variant>[]) {
      warnNamesOf(v.info);
    }
    if (info.object case final object?
        when info.literals == null && info.effectiveKinds & Kind.object != 0) {
      if (named(object) case final named?) warnNames(named.object);
    }
  }

  /// Warns of each `propertyNames` of [object] that does not list the keys
  /// it admits ([_keysAdmitted]) and leaves out keys [object] admits
  /// otherwise, which no Dart map, keyed by any string, says: some of a set
  /// of keys [kinds] tells apart with a value there, or any where it does
  /// not read which keys it admits.
  void warnNames(ObjectFacet object) {
    if (object.closed) return;
    final kinds = this.kinds(object);
    bool admitted(List<Node> schemas) {
      final values = schemas.isNotEmpty
          ? schemas
          : object.closedBeyondPatterns
          ? null
          : object.additional ?? const <Node>[];
      return values != null &&
          (values.isEmpty || !analyzer.meetNodes(values.first, values).isNever);
    }

    for (final node in object.names) {
      if (_namesLeftOut(node.value) != null || _keysAdmitted(node) != null) {
        continue;
      }
      final info = analyzer.analyze(node);
      if (info.admits == null && info.union == null) continue;
      final read = _namePattern(node) != null && kinds != null;
      if (read &&
          !kinds.any(
            (k) => k.rejecting.contains(node) && admitted(k.schemas),
          )) {
        continue;
      }
      analyzer.document.diagnostics.warn(
        node.at,
        'propertyNames is ignored: a Dart map is keyed by any string',
      );
    }
  }

  /// The pattern of the `propertyNames` at [node], where that is all it asks
  /// of keys (beside `type: string`) and Dart reads which keys it matches.
  String? _namePattern(Node node) {
    final m = node.map;
    if (m == null) return null;
    final pattern = m['pattern'];
    if (pattern is! String ||
        !m.keys
            .where((k) => analyzer.refuter.keywords.saysIn(m, k))
            .every(
              (k) => k == 'pattern' || (k == 'type' && m['type'] == 'string'),
            ) ||
        matchSets([pattern]) == null) {
      return null;
    }
    return pattern;
  }

  /// The keys [object]'s patterns tell apart, with the patterns of its
  /// `propertyNames` ([_namePattern]): for each set of them a key matches
  /// and no other ([matchSets]), the schemas of the patterns it matches and
  /// the `propertyNames` that do not admit it, the keys no pattern matches
  /// first. `null` where Dart cannot read which keys they match.
  List<({List<Node> schemas, List<Node> rejecting})>? kinds(
    ObjectFacet object,
  ) {
    final byPattern = <String, List<Node>>{};
    for (final (pattern, s) in object.patterns) {
      (byPattern[pattern] ??= []).add(s);
    }
    final patterns = [...byPattern.keys];
    final names = [
      for (final node in object.names)
        if (_namePattern(node) case final pattern?) (node, pattern),
    ];
    final sets = matchSets([...patterns, for (final (_, p) in names) p]);
    if (sets == null) return null;
    final ordered = [for (final s in sets) s.toList()..sort()]
      ..sort((x, y) {
        for (var i = 0; i < x.length && i < y.length; i++) {
          if (x[i] != y[i]) return x[i].compareTo(y[i]);
        }
        return x.length.compareTo(y.length);
      });
    return [
      for (final set in ordered)
        (
          schemas: [
            for (final (i, pattern) in patterns.indexed)
              if (set.contains(i)) ...byPattern[pattern]!,
          ],
          rejecting: [
            for (final (i, (node, _)) in names.indexed)
              if (!set.contains(patterns.length + i)) node,
          ],
        ),
    ];
  }

  /// Whether the values of [object]'s keys that no property names are in
  /// its type: not where it has none, nor where one of them may be any
  /// value, which makes them all `Object?` (`Lowering`).
  bool othersTyped(ObjectFacet object) {
    if (object.closed) return false;
    final additional = object.additional;
    if (object.closedBeyondPatterns ||
        (additional != null && additional.isNotEmpty)) {
      return true;
    }
    final kinds = this.kinds(object);
    return kinds != null &&
        !kinds.any((k) => k.rejecting.isEmpty && k.schemas.isEmpty);
  }

  /// The keys the `propertyNames` at [node] admits, where its own `pattern`
  /// of fixed text says them ([_patternKeys]) or it lists them (none, where
  /// it admits no string); `null` where it admits any string. The first is
  /// read as keys alone: as a value's schema, a `not` beside the pattern
  /// says what no Dart type does.
  List<String>? _keysAdmitted(Node node) {
    final fixed = _patternKeys(node);
    if (fixed != null) return fixed;
    final info = analyzer.analyze(node);
    List<String>? listedBy(Info info) {
      if (info.isNever || info.effectiveKinds & Kind.string == 0) {
        return const [];
      }
      final literals = info.literals;
      if (literals != null) return [...literals.whereType<String>()];
      final union = info.union;
      if (union == null) return null;
      final keys = <String>[];
      for (final v in union.variants) {
        final listed = listedBy(v.info);
        if (listed == null) return null;
        for (final k in listed) {
          if (!keys.contains(k)) keys.add(k);
        }
      }
      return keys;
    }

    return listedBy(info);
  }

  /// The texts the own `pattern` of the schema at [node] matches, where it
  /// is fixed text ([fixedTexts]), but those the schema rejects; `null`
  /// where it is no such pattern.
  List<String>? _patternKeys(Node node) {
    final texts = switch (node.map?['pattern']) {
      final String pattern => fixedTexts(pattern),
      _ => null,
    };
    if (texts == null) return null;
    return [
      for (final text in texts)
        if (analyzer.refuter.acceptance.acceptsAt(node, text) != false) text,
    ];
  }
}
