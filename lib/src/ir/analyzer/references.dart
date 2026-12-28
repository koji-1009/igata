/// Where references reach, and the schemas that reach themselves without an
/// object or array in between: read from the document alone.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../../loader/pointer.dart';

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
) {
  /// The schemas [check] has checked, by location: the references in them
  /// and in the schemas they reach each reach a schema
  /// ([_checkReferences]), and none of those reaches itself
  /// ([_checkCycles]). A check that throws keeps none, so a schema read
  /// where its reading is taken back is checked again where it is read
  /// again.
  final Set<String> _checked = {};

  /// The schemas [_checkCycles] has read, none of which reaches one that
  /// reaches itself, by [Document.scopedKey].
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
      // In the order they are in.
      pending.addAll(_from(here).reversed);
    }
    return read;
  }

  /// The schemas the one at [here] refers to and its keywords hold, as
  /// [_checkReferences] reads them.
  List<Node> _from(Node here) {
    final m = here.map;
    if (m == null) return const [];
    final found = <Node>[];
    final ref = m[r'$ref'];
    if (ref is String) found.add(document.resolve(here, ref));
    // 3.0: everything next to $ref is ignored.
    if (!_version.isJsonSchema && ref != null) return found;
    final dynamicRef = m[r'$dynamicRef'];
    if (_version.isJsonSchema && dynamicRef is String) {
      found.add(document.resolve(here, dynamicRef));
    }
    final applicators = _version.isJsonSchema ? _applicators31 : _applicators30;
    for (final MapEntry(key: keyword, value: byName) in applicators.entries) {
      final value = m[keyword];
      if (value is! Map<String, Object?> && value is! List<Object?>) {
        continue;
      }
      if ((keyword == 'then' || keyword == 'else') && !m.containsKey('if')) {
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
    return found;
  }

  /// Whether the schema at [from] reaches the one at [to]: by its references
  /// and those of the schemas it holds and reaches.
  bool reaches(Node from, Node to) =>
      (_reaching[to.key] ??= {})[from.key] ??= _reaches([from], to);

  /// What [reaches] has said, by the location of the schema reached and that
  /// of the one it is from.
  final Map<String, Map<String, bool>> _reaching = {};

  /// Whether the schema at [node] reaches itself, as [reaches] says.
  bool reachesItself(Node node) => _reaches(_from(document.enter(node)), node);

  bool _reaches(Iterable<Node> from, Node to) {
    final pending = [...from];
    final seen = <String>{};
    while (pending.isNotEmpty) {
      final here = document.enter(pending.removeLast());
      if (here.key == to.key) return true;
      if (seen.add(here.key)) pending.addAll(_from(here));
    }
    return false;
  }

  /// The schemas that are [declared] which the one at [node] is, refers to
  /// or holds, but not what those reach, which their types tell, unless a
  /// `$dynamicRef` reaches another schema from here than from where they are
  /// ([Document.rescoped]).
  List<Node> declaredIn(Node node, bool Function(Node node) declared) {
    final pending = [node];
    final seen = <String>{};
    final found = <Node>[];
    while (pending.isNotEmpty) {
      final here = document.enter(pending.removeLast());
      if (!seen.add(document.scopedKey(here))) continue;
      if (declared(here)) {
        found.add(here);
        if (!document.rescoped(here)) continue;
      }
      pending
        ..addAll(_from(here))
        ..addAll(targets(here));
    }
    return found;
  }

  /// Throws [GenerateError] where the schema at [node] reaches itself
  /// without an object or array in between: through the schemas that apply
  /// to the value itself ([_inPlace]), whether or not a Dart type says
  /// them. Known by location and the dynamic scope a `$dynamicRef` reads
  /// ([Document.scopedKey]); a schema reached again at its location reaches
  /// itself.
  void _checkCycles(Node node) {
    final path = <String>[];
    void visit(Node at) {
      final here = document.enter(at);
      final key = document.scopedKey(here);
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
  /// ([targets]), its `allOf`, `anyOf` and `oneOf` members, its `not`, its
  /// `if` with its `then` and `else`, and its `dependentSchemas`. 3.0 reads
  /// `$ref`, `allOf`, `anyOf`, `oneOf` and `not`, and only `$ref` where
  /// there is one.
  List<Node> _inPlace(Node here) {
    final m = here.map;
    if (m == null) return const [];
    final out = targets(here);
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

  /// The schemas the references in the schema at [node] reach: its `$ref`'s
  /// and, in 3.1 and 3.2, its `$dynamicRef`'s, from where [node] is reached
  /// ([Document.targets]).
  List<Node> targets(Node node) => [
    for (final t in document.targets(node)) t.node,
  ];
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
