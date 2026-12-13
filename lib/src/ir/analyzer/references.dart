/// Where references reach, and the schemas that reach themselves without an
/// object or array in between: read from the document alone.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../../loader/pointer.dart';
import '../refutation.dart';

/// The key a schema's reading is kept by: the location of [node], and the
/// dynamic scope it is read in where a `$dynamicRef` can read that.
String scopedKey(Document document, Node node) =>
    document.readsScope && node.scope.isNotEmpty
    ? '${node.key} ${node.scope.join(' ')}'
    : node.key;

/// The error of the schema at [at], which reaches itself without an object
/// or array in between by the schemas at [chain], from it to it: named by
/// the component schemas on the way, where there are two or more, else by
/// the last token of each location.
GenerateError cycleError(Node at, List<String> chain) {
  final named = [for (final key in chain) ?_componentName(key)];
  final cycle = (named.length > 1 ? named : chain.map(_shortName)).join(' → ');
  return GenerateError(
    at.at,
    'the schema reaches itself without an object or array in between, '
    'which no Dart type says: $cycle',
  );
}

/// Resolves the references of schemas, and checks that none reaches itself
/// without an object or array in between.
final class References(
  /// The document.
  final Document document,

  /// What schemas do not admit, whose targets are what references reach.
  final Refuter refuter,
) {
  /// The schemas [check] has checked, by location: the references in them
  /// and in the schemas they reach each reach a schema
  /// ([_checkReferences]), and none of those reaches itself
  /// ([_checkCycles]). A check that throws keeps none, so a schema read
  /// where its reading is taken back is checked again where it is read
  /// again.
  final Set<String> _checked = {};

  /// The schemas [_checkCycles] has read, none of which reaches one that
  /// reaches itself, by [scopedKey].
  final Set<String> _acyclic = {};

  OasVersion get _version => document.version;

  /// Checks the schema at [entered] (entered in its own resource): every
  /// reference in it and in the schemas it reaches reaches a schema, and
  /// none of those, nor it in the dynamic scope it is read in, reaches
  /// itself without an object or array in between. Throws [GenerateError].
  void check(Node entered) {
    // What it reaches, which the walks that read it look into, and itself in
    // the dynamic scope it is read in; checked once none of them throws.
    final read = _checkReferences(entered);
    for (final reached in [...read, entered]) {
      _checkCycles(reached);
    }
    _checked.addAll([for (final n in read) n.key]);
  }

  /// Resolves every `$ref` and `$dynamicRef` in the schema at [node], in the
  /// schemas its keywords hold and in those they reach, in what a Dart type
  /// says and in what it ignores (`not`, `contains`, an `if` / `then` /
  /// `else` ignored with a warning) alike: one that reaches nothing is an
  /// error. A `then` or `else` without `if`, which is not read, is not
  /// either. Returns the schemas it reads, those [check] has checked
  /// ([_checked]) left out, with what only they reach. Throws
  /// [GenerateError].
  List<Node> _checkReferences(Node node) {
    final pending = [node];
    final read = <Node>[];
    final seen = <String>{};
    while (pending.isNotEmpty) {
      final here = document.enter(pending.removeLast());
      final key = here.key;
      if (_checked.contains(key) || !seen.add(key)) continue;
      read.add(here);
      final m = here.map;
      if (m == null) continue;
      final found = <Node>[];
      final ref = m[r'$ref'];
      if (ref is String) found.add(document.resolve(here, ref));
      // 3.0: everything next to $ref is ignored.
      if (_version.isJsonSchema || ref == null) {
        final dynamicRef = m[r'$dynamicRef'];
        if (_version.isJsonSchema && dynamicRef is String) {
          found.add(document.resolve(here, dynamicRef));
        }
        final applicators = _version.isJsonSchema
            ? _applicators31
            : _applicators30;
        for (final MapEntry(key: keyword, value: byName)
            in applicators.entries) {
          final value = m[keyword];
          if (value is! Map<String, Object?> && value is! List<Object?>) {
            continue;
          }
          if ((keyword == 'then' || keyword == 'else') &&
              !m.containsKey('if')) {
            continue;
          }
          final holder = here.child(keyword);
          if (byName && value is Map<String, Object?>) {
            for (final name in value.keys) {
              found.add(holder.child(name));
            }
          } else if (value is List<Object?>) {
            for (var i = 0; i < value.length; i++) {
              found.add(holder.child('$i'));
            }
          } else if (!byName && value is Map<String, Object?>) {
            found.add(holder);
          }
        }
      }
      // In the order they are in.
      pending.addAll(found.reversed);
    }
    return read;
  }

  /// Throws [GenerateError] where the schema at [node] reaches itself
  /// without an object or array in between: through the schemas that apply
  /// to the value itself ([_inPlace]), whether or not a Dart type says
  /// them. Known by location and the dynamic scope a `$dynamicRef` reads
  /// ([scopedKey]); a schema reached again at its location reaches itself.
  void _checkCycles(Node node) {
    final path = <String>[];
    void visit(Node at) {
      final here = document.enter(at);
      final key = scopedKey(document, here);
      if (_acyclic.contains(key)) return;
      final i = path.indexOf(here.key);
      if (i >= 0) throw cycleError(here, [...path.sublist(i), here.key]);
      path.add(here.key);
      for (final next in _inPlace(here)) {
        visit(next);
      }
      path.removeLast();
      _acyclic.add(key);
    }

    visit(node);
  }

  /// The schemas that apply to the value of the schema at [here] itself, as
  /// [_checkReferences] reads them: what its `$ref` and `$dynamicRef` reach
  /// ([Refuter.targets]), its `allOf`, `anyOf` and `oneOf` members, its
  /// `not`, its `if` with its `then` and `else`, and its
  /// `dependentSchemas`. 3.0 reads `$ref`, `allOf`, `anyOf`, `oneOf` and
  /// `not`, and only `$ref` where there is one.
  List<Node> _inPlace(Node here) {
    final m = here.map;
    if (m == null) return const [];
    final out = [for (final t in refuter.targets(here)) t.node];
    if (!_version.isJsonSchema && m.containsKey(r'$ref')) return out;
    for (final key in const ['allOf', 'anyOf', 'oneOf']) {
      if (m[key] case final List<Object?> members) {
        for (var i = 0; i < members.length; i++) {
          out.add(here.child(key).child('$i'));
        }
      }
    }
    if (m.containsKey('not')) out.add(here.child('not'));
    if (_version.isJsonSchema) {
      if (m.containsKey('if')) {
        for (final key in _conditionals) {
          if (m.containsKey(key)) out.add(here.child(key));
        }
      }
      if (m['dependentSchemas'] case final Map<String, Object?> byName) {
        for (final name in byName.keys) {
          out.add(here.child('dependentSchemas').child(name));
        }
      }
    }
    return out;
  }

  /// What the `$dynamicRef` [ref] in the schema at [node] reaches: what a
  /// `$ref` would, but where that is a `$dynamicAnchor`, the one of that
  /// name in the outermost resource the value is reached through.
  Located dynamicReach(Node node, String ref) {
    var found = document.locate(node, ref);
    if (document.isDynamicAnchor(found.uri)) {
      final outer = document.dynamicTarget(found.fragment, node.scope);
      if (outer != null) found = document.locate(node, outer);
    }
    return found;
  }

  /// The schemas the references in the schema at [node] reach: its `$ref`'s
  /// and, in 3.1 and 3.2, its `$dynamicRef`'s, from where [node] is reached.
  List<Node> targets(Node node) {
    final m = node.map;
    if (m == null) return const [];
    return [
      if (m[r'$ref'] case final String ref) document.resolve(node, ref),
      if (_version.isJsonSchema)
        if (m[r'$dynamicRef'] case final String ref)
          dynamicReach(node, ref).node,
    ];
  }
}

/// The name of the component schema at [key] (`#/components/schemas/X`),
/// or `null`.
String? _componentName(String key) {
  final tokens = key.substring(key.indexOf('#') + 1).split('/');
  if (tokens.length != 4 ||
      tokens[0].isNotEmpty ||
      tokens[1] != 'components' ||
      tokens[2] != 'schemas') {
    return null;
  }
  return unescapeToken(tokens[3]);
}

/// The last token of the location at [key]: `#` for a file's root.
String _shortName(String key) =>
    unescapeToken(key.substring(key.indexOf('#')).split('/').last);

/// The keywords holding schemas for the value or its members, in a 3.0
/// Schema Object: `true` for those holding a map of them by name.
const _applicators30 = {
  'allOf': false,
  'oneOf': false,
  'anyOf': false,
  'not': false,
  'properties': true,
  'additionalProperties': false,
  'items': false,
};

/// The keywords holding schemas for the value or its members, in JSON
/// Schema 2020-12 (3.1, 3.2): `true` for those holding a map of them by
/// name. `$defs` holds schemas that only references reach; `contentSchema`
/// is not read.
const _applicators31 = {
  'allOf': false,
  'oneOf': false,
  'anyOf': false,
  'not': false,
  'if': false,
  'then': false,
  'else': false,
  'dependentSchemas': true,
  'properties': true,
  'patternProperties': true,
  'additionalProperties': false,
  'unevaluatedProperties': false,
  'propertyNames': false,
  'items': false,
  'prefixItems': false,
  'unevaluatedItems': false,
  'contains': false,
};

const _conditionals = {'if', 'then', 'else'};
