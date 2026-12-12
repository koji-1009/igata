/// Stage 1: reads schemas into [Info]s.
library;

import '../diagnostics.dart';
import '../loader/document.dart';
import '../loader/pointer.dart';
import 'item_counts.dart';
import 'patterns.dart';
import 'refutation.dart';
import 'semantics_ir.dart';
import 'value_sets.dart';
import 'values.dart';

/// Reads schemas, memoized by location.
final class Analyzer(
  /// The document.
  final Document document, {

  /// Read 3.0 `nullable: true` as "this schema or null".
  required final bool looseNullable,
}) {
  /// What schemas do not admit, as their keywords say it.
  late final Refuter refuter = Refuter(document, looseNullable: looseNullable);

  final Map<String, Info> _cache = {};
  final List<String> _stack = [];

  /// The schemas a `$ref` reaches by a JSON Pointer, by node key: the
  /// pointer's last token names one in no named schema (`Lowering`).
  final Set<String> pointedAt = {};

  /// The schemas [analyze] has checked, by location: the references in them
  /// and in the schemas they reach each reach a schema
  /// ([_checkReferences]), and none of those reaches itself
  /// ([_checkCycles]). A check that throws keeps none, so a schema
  /// [_speculate] reads is checked again where it is read again.
  final Set<String> _checked = {};

  /// The schemas [_checkCycles] has read, none of which reaches one that
  /// reaches itself, by [cacheKey].
  final Set<String> _acyclic = {};

  /// How the schemas read their `if` / `then` / `else`, by location
  /// ([_conditionalOf]).
  final Map<String, _Conditional?> _conditionalReads = {};

  /// While [_speculate] runs: how to take back what [analyze],
  /// [_readPassedNots] and [_decide] keep, in order.
  List<void Function()>? _undo;

  /// [body]'s result, with what it reads and says taken back ([_speculate]).
  T speculate<T>(T Function() body) => _speculate(body);

  /// [body]'s result, with what it leaves behind taken back: the schemas it
  /// reads are read again where they are needed, and what that warns of is
  /// warned of then.
  T _speculate<T>(T Function() body) {
    final outer = _undo;
    final undo = _undo = [];
    try {
      return _diagnostics.undone(body);
    } finally {
      _undo = outer;
      for (final u in undo.reversed) {
        u();
      }
    }
  }

  OasVersion get _version => document.version;

  Diagnostics get _diagnostics => document.diagnostics;

  /// What the schema at [node] admits, read in its own resource (an
  /// `$id`). Throws [GenerateError] where it, or a schema it reaches,
  /// reaches itself without an object or array in between
  /// ([_checkCycles]), and where it is being read already: a property or
  /// item read while the schema it reaches is ([_readNow]).
  Info analyze(Node node) {
    final entered = document.enter(node);
    final key = cacheKey(entered);
    final cached = _cache[key];
    if (cached != null) return cached;
    // What it reaches, which the walks that read it look into, and itself in
    // the dynamic scope it is read in; checked once none of them throws.
    final read = _checkReferences(entered);
    for (final reached in [...read, entered]) {
      _checkCycles(reached);
    }
    _checked.addAll([for (final n in read) n.key]);
    final at = _stack.indexOf(entered.key);
    if (at >= 0) throw _cycle(entered, [..._stack.sublist(at), entered.key]);
    _stack.add(entered.key);
    try {
      final info = _read(entered);
      _cache[key] = info;
      _undo?.add(() => _cache.remove(key));
      return info;
    } finally {
      _stack.removeLast();
    }
  }

  /// The key [analyze] keeps what [node] admits by: its location, and the
  /// dynamic scope it is read in where a `$dynamicRef` can read that.
  String cacheKey(Node node) => document.readsScope && node.scope.isNotEmpty
      ? '${node.key} ${node.scope.join(' ')}'
      : node.key;

  /// What [analyze] made of [node], where it has (`null` where it has not):
  /// it reads nothing.
  Info? analyzed(Node node) => _cache[cacheKey(document.enter(node))];

  /// The value of a property its [facet] says: its schemas met, or one of
  /// its parts', where it has parts, among the values it is within. Known
  /// by what it meets and where it is restricted ([Info.meets]).
  Info propertyInfo(PropertyFacet facet) {
    final parts = facet.parts;
    var info = parts == null
        ? meetNodes(_facetNode(facet), facet.schemas)
        : _oneOfParts(facet, parts);
    for (final (set, at) in facet.within) {
      final left = restrict(info, set);
      if (left == null || identical(left, info)) continue;
      info = left.copyWith(meets: '${identity(info)} within ${at.at}');
    }
    return info;
  }

  /// The value of a property of [parts] ([facet]'s): one of theirs.
  Info _oneOfParts(PropertyFacet facet, List<PropertyFacet> parts) {
    final variants = [
      for (final p in parts) Variant(_facetNode(p), propertyInfo(p)),
    ];
    return _unionInfo(_facetNode(facet), variants, true, null).copyWith(
      meets:
          'one of ${[for (final v in variants) identity(v.info)].join(' | ')}',
    );
  }

  /// Where the property [facet] says is: its first schema, else where its
  /// value is restricted. (A facet of parts has the schemas of its first,
  /// which has the schema of the `if` that tells them apart.)
  static Node _facetNode(PropertyFacet facet) =>
      facet.schemas.isNotEmpty ? facet.schemas.first : facet.within.first.$2;

  /// The schemas of one property or item, met. A meet of several is known
  /// by what it meets ([Info.meets]), the same wherever they are met.
  Info meetNodes(Node at, List<Node> schemas) {
    if (schemas.isEmpty) return Info(node: at);
    if (schemas.length == 1) return analyze(schemas.single);
    final parts = [for (final s in schemas) analyze(s)];
    final met = meet(at, parts);
    if (met.alias != null || met.meets != null) return met;
    return met.copyWith(
      meets: [
        for (var i = 0; i < parts.length; i++)
          switch (parts[i].alias) {
            final alias? => cacheKey(alias),
            null => cacheKey(document.enter(schemas[i])),
          },
      ].join(' & '),
    );
  }

  /// An item of [item], [at]'s, that matches one of [alternatives] (each
  /// the schemas it meets) at least (see [ItemsAnyOf]). Known by what it
  /// meets ([Info.meets]), the same wherever it is.
  Info anyOfItem(Node at, Info item, List<List<Node>> alternatives) {
    String key(List<Node> schemas) =>
        schemas.map((n) => cacheKey(document.enter(n))).join(' & ');
    // There are two at least: the `contains` of several schemas, or one
    // beside the items ([ItemsAnyOf]).
    final variants = [
      for (final alt in alternatives)
        Variant(alt.first, meetNodes(alt.first, alt)),
    ];
    final any = _unionInfo(
      at,
      variants,
      false,
      null,
      passes: variants.every((v) => !_says(v.info)),
    );
    return meet(at, [item, any]).copyWith(
      meets:
          '${identity(item)} & any of '
          '${[for (final alt in alternatives) key(alt)].join(' | ')}',
    );
  }

  /// Resolves every `$ref` and `$dynamicRef` in the schema at [node], in the
  /// schemas its keywords hold and in those they reach, in what a Dart type
  /// says and in what it ignores (`not`, `contains`, an `if` / `then` /
  /// `else` ignored with a warning) alike: one that reaches nothing is an
  /// error. A `then` or `else` without `if`, which is not read, is not
  /// either. Returns the schemas it reads, those [analyze] has checked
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
  /// ([cacheKey]); a schema reached again at its location reaches itself.
  void _checkCycles(Node node) {
    final path = <String>[];
    void visit(Node at) {
      final here = document.enter(at);
      final key = cacheKey(here);
      if (_acyclic.contains(key)) return;
      final i = path.indexOf(here.key);
      if (i >= 0) throw _cycle(here, [...path.sublist(i), here.key]);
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

  /// The error of the schema at [at], which reaches itself without an
  /// object or array in between by the schemas at [chain], from it to it:
  /// named by the component schemas on the way, where there are two or
  /// more, else by the last token of each location.
  GenerateError _cycle(Node at, List<String> chain) {
    final named = [for (final key in chain) ?_componentName(key)];
    final cycle = (named.length > 1 ? named : chain.map(_shortName)).join(
      ' → ',
    );
    return GenerateError(
      at.at,
      'the schema reaches itself without an object or array in between, '
      'which no Dart type says: $cycle',
    );
  }

  /// The name of the component schema at [key] (`#/components/schemas/X`),
  /// or `null`.
  static String? _componentName(String key) {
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
  static String _shortName(String key) =>
      unescapeToken(key.substring(key.indexOf('#')).split('/').last);

  Info _read(Node node) {
    final m = node.map;
    if (m != null &&
        !_perPart.contains(cacheKey(node)) &&
        _leftToConditional(node, m) &&
        _speculate(() => _readPerPart(node) != null)) {
      final read = _readPerPart(node);
      if (read != null) return read;
    }
    return _readSchema(node)!;
  }

  /// The schemas being read with the `if` / `then` / `else` that decides
  /// what is left to their `unevaluatedProperties` / `unevaluatedItems` read
  /// part by part ([_readPerPart]), by key ([cacheKey]).
  final Set<String> _perPart = {};

  /// Whether what is left to the `unevaluatedProperties` or
  /// `unevaluatedItems` of the schema [m] at [node] depends on an `if` /
  /// `then` / `else` that asks something, in it or in the schemas its
  /// `allOf` lists, alone: read part by part, nothing else leaves it to the
  /// value ([_evaluatesUnread], [_evaluatesUnreadItems]).
  bool _leftToConditional(Node node, Map<String, Object?> m) {
    if (!_version.isJsonSchema) return false;
    const conditional = 'if / then / else';
    if (!m.containsKey('additionalProperties') &&
        _unevaluated(m, 'unevaluatedProperties') == null &&
        m.containsKey('unevaluatedProperties') &&
        _asksOfRest(m['unevaluatedProperties']) &&
        _evaluatesUnread(node, const {}, {}, top: true) == conditional &&
        _evaluatesUnread(node, const {}, {}, top: true, perPart: true) ==
            null) {
      return true;
    }
    final up = m['unevaluatedItems'];
    return !m.containsKey('items') &&
        _evaluatingItems.any(m.containsKey) &&
        (up == false || (up is Map<String, Object?> && !_isEmpty(up))) &&
        _evaluatesUnreadItems(node, {}, top: true) == conditional &&
        _evaluatesUnreadItems(node, {}, top: true, perPart: true) == null;
  }

  /// What the schema at [node] admits, with the `if` / `then` / `else` that
  /// decides what is left to its `unevaluatedProperties` /
  /// `unevaluatedItems` read part by part, each part with what it
  /// evaluates (design: if / then / else): `null` where they are not read so
  /// ([_decided]).
  Info? _readPerPart(Node node) {
    final key = cacheKey(node);
    _perPart.add(key);
    try {
      return _readSchema(node);
    } finally {
      _perPart.remove(key);
    }
  }

  /// What the schema at [node] admits; read part by part ([_perPart]),
  /// `null` where the `if` / `then` / `else` is not read so.
  Info? _readSchema(Node node) {
    final value = node.value;
    if (value == true) return Info(node: node);
    if (value == false) {
      return Info(node: node, kinds: 0, said: true, constraint: true);
    }
    final m = node.map;
    // A value that is not a schema says nothing.
    if (m == null) return Info(node: node);
    if (_version.isJsonSchema && m.containsKey(r'$schema')) {
      readDialect(childAt(node, r'$schema'), m[r'$schema']);
    }
    final parts = <Info>[];
    // The values the nots of what it is read with (the schemas its
    // references reach, its allOf members) list of kinds they pass.
    final passedNots = <(Node, List<(Object?, Node)>)>[];
    // The if / then / else its references' targets and its allOf members
    // ignore alone, read again here; and their nots.
    final unread = <Node>[];
    final ignoredNots = <Node>[];
    final ref = m[r'$ref'];
    if (ref is String) {
      final target = document.locate(node, ref);
      final hash = ref.indexOf('#');
      if (hash >= 0 && ref.startsWith('/', hash + 1)) {
        pointedAt.add(target.node.key);
      }
      final refInfo = _reference(node, target);
      passedNots.addAll(_passedNotsOf(target.node));
      unread.addAll(_unreadOf(target.node));
      ignoredNots.addAll(_ignoredNotsOf(target.node));
      if (!_version.isJsonSchema) {
        // 3.0: everything next to $ref is ignored, but description.
        final description = m['description'];
        var result = refInfo.copyWith(
          node: node,
          doc: description is String
              ? Doc(description: description).orElse(refInfo.doc)
              : null,
        );
        if (looseNullable && m['nullable'] == true) result = _addNull(result);
        return result;
      }
      parts.add(refInfo);
    } else if (ref != null) {
      throw GenerateError(childAt(node, r'$ref'), r'$ref must be a string');
    }
    final dynamicRef = m[r'$dynamicRef'];
    if (_version.isJsonSchema && dynamicRef is String) {
      final target = _dynamicReach(node, dynamicRef);
      parts.add(_reference(node, target));
      passedNots.addAll(_passedNotsOf(target.node));
      unread.addAll(_unreadOf(target.node));
      ignoredNots.addAll(_ignoredNotsOf(target.node));
    }
    parts.insert(0, _own(node, m));
    final allOf = m['allOf'];
    if (allOf is List<Object?>) {
      final allOfNode = node.child('allOf');
      for (var i = 0; i < allOf.length; i++) {
        final member = document.enter(allOfNode.child('$i'));
        parts.add(analyze(member));
        unread.addAll(_unreadOf(member));
        passedNots.addAll(_passedNotsOf(member));
        ignoredNots.addAll(_ignoredNotsOf(member));
      }
    }
    // What the schema's parts admit before its oneOf and anyOf are met.
    final beforeUnions = [...parts];
    final unions = <(List<Variant>, bool)>[];
    for (final (key, exactlyOne) in const [('oneOf', true), ('anyOf', false)]) {
      final members = m[key];
      if (members is! List<Object?>) continue;
      final membersNode = node.child(key);
      final declared = m['properties'];
      unions.add((
        [
          for (var i = 0; i < members.length; i++)
            Variant(
              membersNode.child('$i'),
              analyze(membersNode.child('$i')),
              keys: exactlyOne
                  ? _memberKeys(
                      membersNode.child('$i'),
                      declared is Map<String, Object?> ? declared : null,
                    )
                  : null,
            ),
        ],
        exactlyOne,
      ));
    }
    if (unions.isNotEmpty) {
      final groups = [for (final (variants, _) in unions) variants];
      final kinds = _schemaKinds(parts, groups);
      // Where keywords alone say its kinds (a member that says nothing makes
      // its group say nothing), its own among them, each member is of those
      // kinds, and the union is a union of kinds.
      final keyed =
          kinds != 0 &&
          _saidKinds(parts) == null &&
          !groups.any((g) => g.isNotEmpty && g.every((v) => _says(v.info))) &&
          parts.any((p) => _keyedOf(p) != 0);
      for (final (variants, exactlyOne) in unions) {
        final passed = [
          for (final v in variants)
            for (final p in _passing(v, kinds, node))
              keyed ? _ofKinds(p, kinds) : p,
        ];
        parts.add(
          _unionInfo(
            node,
            exactlyOne ? _shared(passed) : passed,
            exactlyOne,
            _discriminator(node, m),
            // No member says its kinds: the others pass where it is met.
            passes: variants.every((v) => !_says(v.info)),
            ofKinds: keyed,
          ),
        );
      }
    }
    var met =
        _oneOfRest(node, m, [
          ...beforeUnions,
          if (unions.length == 2) parts.last,
        ]) ??
        meet(node, parts);
    final conditional = _conditionalOf(node, m);
    // else read for every value is what the schema says where none of its
    // values passes if.
    if (conditional != null &&
        conditional.everyValue &&
        _ifAdmitsNone(node, node, met)) {
      _diagnostics.retract(childAt(node, 'if'), _elseForEveryValue);
    }
    final read = conditional == null
        ? null
        : _conditional(node, m, met, conditional);
    if (read != null) {
      met = read;
    } else if (_asksConditional(m)) {
      // Ignored alone where no Dart type says the values `if` does not
      // admit of what the schema admits ([_conditional]).
      if (conditional != null) {
        _diagnostics.warn(childAt(node, 'if'), _conditionalIgnored);
      }
      unread.insert(0, node);
    }
    // Read part by part, the one if / then / else is read.
    final perPart = _perPart.contains(cacheKey(node));
    if (perPart && unread.length != 1) return null;
    if (unread.isNotEmpty) met = _decide(node, met, unread);
    if (perPart && _unread.containsKey(cacheKey(node))) return null;
    var result = _dependentKeys(
      node,
      m,
      _dependentAbsent(m, _excluded(node, _evaluated(met))),
    );
    final rejected = m.containsKey('not') ? _notValuesOf(node) : null;
    if (rejected != null) {
      result = _notValues(node, result, rejected);
      passedNots.insert(0, (node, rejected));
    }
    if (passedNots.isNotEmpty) {
      result = _readPassedNots(node, result, passedNots);
    }
    result = _readIgnoredNots(node, result, ignoredNots);
    if (!_version.isJsonSchema && looseNullable && m['nullable'] == true) {
      result = _addNull(result);
    }
    return result;
  }

  /// What the schema [m] at [node] admits where a member of its `oneOf`
  /// admits every value: a value that member admits and another too is in
  /// two, so the values [parts] (the schema's other parts) admit that no
  /// other member admits (as the values `not` leaves, [Refuter.refuted],
  /// and for a member of `contains` alone, the arrays none of whose items
  /// it admits); none where two members admit every value. `null` where no
  /// member does, and where a Dart type does not say what another leaves.
  Info? _oneOfRest(Node node, Map<String, Object?> m, List<Info> parts) {
    final members = m['oneOf'];
    if (members is! List<Object?>) return null;
    final membersNode = node.child('oneOf');
    final all = [
      for (var i = 0; i < members.length; i++)
        if (refuter.admitsEvery(membersNode.child('$i'))) i,
    ];
    if (all.isEmpty) return null;
    // With what the member that admits every value declares.
    var rest = meet(node, [
      ...parts,
      analyze(membersNode.child('${all.first}')),
    ]);
    if (all.length > 1) return _never(rest);
    for (var i = 0; i < members.length; i++) {
      if (i == all.single) continue;
      final member = membersNode.child('$i');
      final set = refuter.refuted(member, [node]);
      final left = set != null
          ? restrict(rest, set)
          : _containingNone(node, member, rest);
      if (left == null) return null;
      rest = left;
    }
    return rest.copyWith(constraint: true);
  }

  /// [info], what the schema at [node] admits, with the arrays none of whose
  /// items the `contains` of the schema at [member] admits, where that is
  /// all it says and a Dart type says the values it does not admit
  /// ([Refuter.refuted]): no other value, which that `contains` admits.
  /// `null` where it says more or they are not said.
  Info? _containingNone(Node node, Node member, Info info) {
    final s = document.enter(member).map;
    if (s == null ||
        !s.containsKey('contains') ||
        !s.keys.every((k) => k == 'contains' || _isAnnotation(k))) {
      return null;
    }
    final contains = document.enter(member).child('contains');
    final left = refuter.refuted(contains, const []);
    if (left == null) return null;
    return meet(node, [
      info,
      Info(
        node: member,
        kinds: Kind.array,
        said: true,
        array: ArrayFacet(within: [ItemsWithin(0, left, contains.at)]),
        constraint: true,
      ),
    ]);
  }

  /// Whether the schema [m] has an `if` / `then` / `else` that asks
  /// something: `if` and `then` or `else`, in 3.1 and 3.2.
  bool _asksConditional(Map<String, Object?> m) =>
      _version.isJsonSchema &&
      m.containsKey('if') &&
      (m.containsKey('then') || m.containsKey('else'));

  /// How the schema [m] at [node] reads its `if` / `then` / `else`: the
  /// value is as `then` says where `if` admits it, and as `else` says where
  /// it does not (kanagata's `conditionalParts`), where a Dart type says the
  /// values `if` does not admit ([Refuter.refuted]) of the kinds the schema
  /// and `else` are ([restrict]); else `else` is read for every value. Where
  /// both parts can be objects, or both arrays, Dart has no type for them
  /// apart (no union of the shapes of one kind made from them); there, and
  /// where `if` and `then` are all there is and the values `if` does not
  /// admit are not said, it is ignored (`null`; [_warnConditional]). Read
  /// from the kinds the schema, `if`, `then` and `else` admit at most,
  /// before they are read.
  _Conditional? _conditionalOf(Node node, Map<String, Object?> m) {
    if (!_asksConditional(m)) return null;
    final here = document.enter(node);
    final key = cacheKey(here);
    if (_conditionalReads.containsKey(key)) return _conditionalReads[key];
    final hasElse = m.containsKey('else') && m['else'] != true;
    final kinds = _kindsAtMost(here);
    final otherwise =
        kinds & (hasElse ? _kindsAtMost(here.child('else')) : Kind.all);
    var refuted = refuter.refuted(here.child('if'), [here]);
    if (refuted != null && !_restrictable(otherwise, refuted)) refuted = null;
    _Conditional? read;
    if (refuted != null || hasElse) {
      final first =
          kinds &
          _kindsAtMost(here.child('if')) &
          (m.containsKey('then') ? _kindsAtMost(here.child('then')) : Kind.all);
      final second = otherwise & (refuted?.kindsOf ?? Kind.all);
      if (first & second & (Kind.object | Kind.array) == 0) {
        read = _Conditional(
          refuted,
          first,
          second,
          everyValue: refuted == null && otherwise != 0,
        );
      }
    }
    return _conditionalReads[key] = read;
  }

  /// Warns where the `if` / `then` / `else` of the schema [m] at [node] is
  /// ignored, and where its `else` is read for every value: values `if`
  /// admits that `then` does not and `else` does are typed too
  /// ([_conditionalOf]).
  void _warnConditional(Node node, Map<String, Object?> m) {
    if (!_asksConditional(m)) return;
    final read = _conditionalOf(node, m);
    if (read == null) {
      _diagnostics.warn(childAt(node, 'if'), _conditionalIgnored);
    } else if (read.everyValue) {
      _diagnostics.warn(childAt(node, 'if'), _elseForEveryValue);
    }
  }

  static const _elseForEveryValue =
      'if / then / else: Dart has no type for the values if does not admit; '
      'else is read for every value';

  static const _conditionalIgnored =
      'if / then / else is ignored: Dart has no type for a value that '
      'depends on another';

  /// The schemas whose `if` / `then` / `else` is ignored alone (see
  /// [_conditionalOf]) and what the schema they are in admits does not
  /// read ([_decided]), by the key of that schema ([cacheKey]): its own, and
  /// those of the schemas its `allOf` lists in it, which read the same
  /// value. A schema it is in the `allOf` of reads them again.
  final Map<String, List<Node>> _unread = {};

  /// What [_unread] keeps for the schema at [node], which is read.
  List<Node> _unreadOf(Node node) =>
      _unread[cacheKey(document.enter(node))] ?? const [];

  /// The schemas whose `not` no Dart type says alone ([_not], [_notValues])
  /// and what the schema they are in admits does not apply either
  /// ([_applyNot]), by the key of that schema ([cacheKey]): its own, and
  /// those of the schemas it is read with (its `allOf` members, the targets
  /// of its references). A schema it is read with applies them again.
  final Map<String, List<Node>> _ignoredNots = {};

  /// The schemas whose own `not` [_not] or [_notValues] ignores, by key.
  final Set<String> _notIgnoredAt = {};

  /// What [_ignoredNots] keeps for the schema at [node], which is read.
  List<Node> _ignoredNotsOf(Node node) =>
      _ignoredNots[cacheKey(document.enter(node))] ?? const [];

  /// Keeps that the `not` of the schema at [node] is ignored there.
  void _notIgnored(Node node) {
    final key = cacheKey(node);
    if (_notIgnoredAt.add(key)) _undo?.add(() => _notIgnoredAt.remove(key));
  }

  /// [result], what the schema at [node] admits, with the `not` of the
  /// schema at [c] (one [node] is read with, which ignores it alone)
  /// applied: the values it lists left out, or what it leaves kept
  /// ([restrict]); `null` where a Dart type says neither of [result].
  Info? _applyNot(Node node, Info result, Node c) {
    final values = _notValuesOf(c);
    if (values != null) {
      final m = node.map!;
      final staying = <int>{};
      final left = _leaveOut(
        result,
        [for (final (v, _) in values) v],
        staying,
        <int>{},
        emptyOnly: countOf(m['maxLength']) == 0 && admitting(m, _version)(''),
      );
      return staying.isEmpty ? left : null;
    }
    final left = refuter.refuted(c.child('not'), [c, node]);
    if (left == null) return _notListed(result, c);
    return restrict(result, left)?.copyWith(constraint: true);
  }

  /// [result] without the values it lists that the `not` of the schema at
  /// [c] rejects, where it decides each ([Refuter.acceptsAt]); `null` where
  /// it lists none or one is not decided.
  Info? _notListed(Info result, Node c) {
    final listed = result.literals;
    if (listed == null) return null;
    final notNode = c.child('not');
    final admits = [for (final v in listed) refuter.acceptsAt(notNode, v)];
    if (admits.contains(null)) return null;
    return restrict(
      result,
      ValueSet(
        values: [
          for (var i = 0; i < listed.length; i++)
            if (admits[i] == false) listed[i],
        ],
      ),
    );
  }

  /// [result], what the schema at [node] admits, with the nots of [nots]
  /// (the schemas it is read with ignore them alone) applied where a Dart
  /// type says them of it ([_applyNot]); their warnings are taken back
  /// where they are in it. Those left, and its own where it ignores it, are
  /// kept for a schema it is read with.
  Info _readIgnoredNots(Node node, Info result, List<Node> nots) {
    final left = <Node>[];
    if (_notIgnoredAt.contains(cacheKey(node))) {
      // Its own, decided on each value it lists.
      final listed = _notListed(result, node);
      if (listed == null) {
        left.add(node);
      } else {
        result = listed;
        _retractNot(node);
      }
    }
    for (final c in nots) {
      final applied = _applyNot(node, result, c);
      if (applied == null) {
        if (!left.any((n) => n.key == c.key)) left.add(c);
        continue;
      }
      result = applied;
      if (_within(c, node)) _retractNot(c);
    }
    if (left.isNotEmpty) {
      final key = cacheKey(node);
      _ignoredNots[key] = left;
      _undo?.add(() => _ignoredNots.remove(key));
    }
    return result;
  }

  /// Whether the schema at [c] is the schema at [node] or in it: not one a
  /// reference reaches, whose own type is another.
  static bool _within(Node c, Node node) =>
      c.key == node.key || c.key.startsWith('${node.key}/');

  /// Takes back the warnings that the `not` of the schema at [c] is
  /// ignored, as a whole or for a value.
  void _retractNot(Node c) {
    void retract(String at, String message) {
      if (_diagnostics.warnings.any(
        (d) => d.at == at && d.message == message,
      )) {
        _diagnostics.retract(at, message);
      }
    }

    retract(childAt(c, 'not'), _notIgnoredMessage);
    for (final (_, at) in _notValuesOf(c) ?? const <(Object?, Node)>[]) {
      retract(at.at, _notIgnoredForValue);
    }
  }

  /// The schemas whose `not` lists values of kinds the schema they are in
  /// passes without saying them, with those values (each with where it is),
  /// by the key of that schema ([cacheKey]): its own, and those of the
  /// schemas it is read with (the targets of its references, its `allOf`
  /// members). A schema it is read with leaves them out where it says
  /// their kinds ([_readPassedNots]), and so does a part of an `if` /
  /// `then` / `else` it is in ([_withoutPassedNots]).
  final Map<String, List<(Node, List<(Object?, Node)>)>> _passedNots = {};

  /// What [_passedNots] keeps for the schema at [node], which is read.
  List<(Node, List<(Object?, Node)>)> _passedNotsOf(Node node) =>
      _passedNots[cacheKey(document.enter(node))] ?? const [];

  /// [result], what the schema at [node] admits, without the values the
  /// `not` of each of [nots] lists of the kinds it says ([_leavePassedOut]).
  /// Those of kinds it passes without saying them are kept for a schema
  /// [node] is read with.
  Info _readPassedNots(
    Node node,
    Info result,
    List<(Node, List<(Object?, Node)>)> nots,
  ) {
    final (read, kept) = _leavePassedOut(node, result, nots);
    final key = cacheKey(node);
    // A schema is read once, where [analyze] has not kept it: none were
    // kept for it before a read that is undone.
    if (kept.isNotEmpty) {
      _passedNots[key] = kept;
      _undo?.add(() => _passedNots.remove(key));
    }
    return read;
  }

  /// [result], what the schema at [node] admits, without the values the
  /// `not` of each of [nots] lists of the kinds it says ([_notValues]):
  /// those of its own `not`, which [_notValues] has read, are not read
  /// again; and the others, of kinds it passes without saying them.
  (Info, List<(Node, List<(Object?, Node)>)>) _leavePassedOut(
    Node node,
    Info result,
    List<(Node, List<(Object?, Node)>)> nots,
  ) {
    final kept = <(Node, List<(Object?, Node)>)>[];
    for (final (c, values) in nots) {
      final here = <(Object?, Node)>[];
      final passed = <(Object?, Node)>[];
      for (final entry in values) {
        final kind = Kind.of(entry.$1);
        if (result.effectiveKinds & kind != 0) {
          if (!identical(c, node)) here.add(entry);
        } else if (result.kinds & kind != 0) {
          passed.add(entry);
        }
      }
      if (here.isNotEmpty) result = _notValues(c, result, here, within: node);
      if (passed.isNotEmpty) kept.add((c, passed));
    }
    return (result, kept);
  }

  /// [part], a part of the `if` / `then` / `else` of a schema met with
  /// what the schema at [node] admits, without the values the nots of
  /// [read] (the `if` and `then` it meets, or the `else`) list of kinds
  /// they pass and [part] says ([_passedNots]).
  Info _withoutPassedNots(Node node, Info part, List<Node> read) =>
      _leavePassedOut(node, part, [
        for (final r in read) ..._passedNotsOf(r),
      ]).$1;

  /// [met], what the schema at [node] admits with the `if` / `then` /
  /// `else` of each of [unread] (it, or schemas its `allOf` lists in it)
  /// ignored, with those read whose part [met] decides ([_decided]), their
  /// warnings taken back; those left are kept for a schema [node] is in the
  /// `allOf` of to read.
  Info _decide(Node node, Info met, List<Node> unread) {
    final List<Node> left;
    (met, left) = _readDecided(node, met, unread);
    final key = cacheKey(node);
    // A schema is read once, where [analyze] has not kept it: none were
    // kept for it before a read that is undone.
    if (left.isNotEmpty) {
      _unread[key] = left;
      _undo?.add(() => _unread.remove(key));
    }
    return met;
  }

  /// [met], what the schema at [node] admits with the `if` / `then` /
  /// `else` of each of [unread] ignored, with those read whose part [met]
  /// decides ([_decided]), their warnings taken back; and those left.
  (Info, List<Node>) _readDecided(Node node, Info met, List<Node> unread) {
    var left = unread;
    var changed = true;
    while (changed && left.isNotEmpty) {
      changed = false;
      final next = <Node>[];
      for (final c in left) {
        final decided = _decided(node, c, met);
        if (decided == null) {
          next.add(c);
          continue;
        }
        met = decided;
        changed = true;
        // One in a schema a reference reaches is ignored still in that
        // schema's own type.
        if (_within(c, node)) {
          _diagnostics.retract(childAt(c, 'if'), _conditionalIgnored);
        }
      }
      left = next;
    }
    return (met, left);
  }

  /// [met], what the schema at [node] admits with the `if` / `then` /
  /// `else` of the schema at [c] (it, or one its `allOf` lists in it)
  /// ignored, with it read where [met] decides which part holds: `else`
  /// (nothing where there is none) where `if` admits none of its values,
  /// `if` and `then` where `if` admits each (each it lists, where it lists
  /// them, `if` checked on them); [met] as it is where `then`
  /// and `else` add nothing a Dart type says ([_addsNothingSaid]); one shape
  /// where the parts differ in the value of one property alone
  /// ([_byProperty]); the parts, each with what it evaluates, where they
  /// make one Dart type ([_partsRead]); each kind of value it has apart,
  /// where each decides it ([_byKind]). `null` where [met] does not decide
  /// it. Where [node] is read part by part ([_perPart]), only those that
  /// read the parts with what each evaluates.
  Info? _decided(Node node, Node c, Info met) {
    final apart = _perPart.contains(cacheKey(node));
    return _decidedWhole(node, c, met, apart: apart) ??
        (apart ? null : _byKind(node, c, met));
  }

  /// [met] with the `if` / `then` / `else` of the schema at [c] read in the
  /// values of each kind [met] has apart ([_decidedWhole]; `null` with the
  /// first kind), where each decides it and each is said by a Dart type
  /// (nothing in them is ignored with a warning): a union of the kinds, in
  /// their order. `null` where one does not, and where [met] has one kind
  /// or is already a union or a list of values. Checked without keeping
  /// what it reads.
  Info? _byKind(Node node, Node c, Info met) {
    if (met.union != null || met.literals != null) return null;
    final kinds = met.effectiveKinds;
    final groups = [
      for (final k in const [
        Kind.object,
        Kind.array,
        Kind.string,
        Kind.number,
        Kind.boolean,
      ])
        if (kinds & k != 0) k,
    ];
    if (groups.length < 2) return null;
    Info? read() {
      final regions = <Variant>[];
      for (var i = 0; i < groups.length; i++) {
        final k = groups[i] | (i == 0 ? kinds & Kind.nul : 0);
        // Whole kinds of what is neither a union nor a list of values.
        final region = restrict(met, ValueSet(kinds: k))!;
        final decided = _decidedWhole(node, c, region);
        if (decided == null) return null;
        if (!decided.isNever) {
          regions.add(Variant(c, decided.copyWith(doc: Doc.none)));
        }
      }
      return _partsLeft(node, met, regions, true, null);
    }

    final said = _speculate(() {
      final before = {..._diagnostics.warnings};
      final shape = read();
      return shape != null && _diagnostics.warnings.every(before.contains);
    });
    if (!said) return null;
    return read();
  }

  /// [met] with the `if` / `then` / `else` of the schema at [c] read where
  /// [met] as a whole decides it (see [_decided]); [apart], by the readings
  /// that read the parts with what each evaluates.
  Info? _decidedWhole(Node node, Node c, Info met, {bool apart = false}) {
    final m = c.map!;
    final ifNode = c.child('if');
    // Whether if admits each of the values [met] lists, or none of them.
    final listed = met.literals;
    final verdicts = listed == null || listed.isEmpty
        ? const <bool?>{}
        : {for (final v in listed) refuter.acceptsAt(ifNode, v)};
    final admitted = verdicts.length == 1 ? verdicts.single : null;
    // Where if admits some of them and not the others: those it admits
    // with then, and the others with else.
    if (verdicts.length == 2 && !verdicts.contains(null)) {
      final admits = [for (final v in listed!) refuter.acceptsAt(ifNode, v)];
      Info side(bool passes, String part) {
        final region = restrict(
          met,
          ValueSet(
            values: [
              for (var i = 0; i < listed.length; i++)
                if (admits[i] == passes) listed[i],
            ],
          ),
        )!;
        if (!m.containsKey(part)) return region;
        final n = c.child(part);
        return _withoutPassedNots(node, meet(node, [region, analyze(n)]), [n]);
      }

      final sides = [side(true, 'then'), side(false, 'else')];
      // The values either side keeps, in the order they are listed in.
      return restrict(
        met,
        ValueSet(
          values: [
            for (final v in listed)
              if (sides.any((p) => _mayAdmit(p, v))) v,
          ],
        ),
      )!;
    }
    if (admitted == false || _ifAdmitsNone(node, c, met)) {
      if (!m.containsKey('else')) return met;
      final elseNode = c.child('else');
      return _withoutPassedNots(node, meet(node, [met, analyze(elseNode)]), [
        elseNode,
      ]).copyWith(doc: met.doc);
    }
    final refuted = refuter.refuted(ifNode, [c, node]);
    final always =
        admitted == true ||
        (refuted != null &&
            _speculate(() {
              final rest = restrict(met, refuted);
              return rest != null && _admitsNone(rest);
            }));
    if (always) {
      // Of values if admits each of, it says nothing more.
      final read = [
        if (admitted != true) ifNode,
        if (m.containsKey('then')) c.child('then'),
      ];
      return _withoutPassedNots(
        node,
        meet(node, [met, ...read.map(analyze)]),
        read,
      ).copyWith(doc: met.doc);
    }
    if (apart) return _partsRead(node, c, met, refuted);
    if (_addsNothingSaid(node, c, met, refuted)) return met;
    return _byProperty(node, c, met, refuted) ??
        _partsRead(node, c, met, refuted);
  }

  /// [met], what the schema at [node] admits, with the `if` / `then` /
  /// `else` of the schema at [c] read where its parts, each met with [met]
  /// and with what it evaluates ([_evaluated]), make one Dart type (design:
  /// if / then / else): the other where one admits no value, as an anyOf
  /// where they are lists of one list type ([_listsMerge]), and as a union
  /// of a class each where they and [met] are objects alone
  /// ([_objectsAlone]), documented by `then` and `else`. The part
  /// of `else` has the values `if` does not admit ([refuted]); where no
  /// Dart type says them, every value, with a warning where it has one `if`
  /// may admit ([_ifAdmitsNoneOf]), which without `else` is the schema: not
  /// read. Each said by a Dart type (nothing in them is ignored with a
  /// warning); `null` where they do not make one. Checked without keeping
  /// what it reads.
  Info? _partsRead(Node node, Node c, Info met, ValueSet? refuted) {
    final m = c.map!;
    final ifNode = c.child('if');
    final thenNode = m.containsKey('then') ? c.child('then') : null;
    final elseNode = m.containsKey('else') ? c.child('else') : null;
    // The parts read, and whether else is read for values if may admit.
    (Info, bool)? read() {
      final parts = [ifNode, ?thenNode];
      final first = _evaluated(
        _withoutPassedNots(
          node,
          meet(node, [met, ...parts.map(analyze)]),
          parts,
        ),
      );
      final otherwise = _evaluated(
        elseNode == null
            ? met
            : _withoutPassedNots(node, meet(node, [met, analyze(elseNode)]), [
                elseNode,
              ]),
      );
      final restricted = refuted == null ? null : restrict(otherwise, refuted);
      final second = restricted ?? otherwise;
      final unsaid =
          restricted == null &&
          !_admitsNone(second) &&
          !_ifAdmitsNoneOf(node, c, second);
      if (unsaid && elseNode == null) return null;
      if (_admitsNone(first)) return (second, unsaid);
      if (_admitsNone(second)) return (first, false);
      // Of several kinds, objects are read apart ([_byKind]).
      final lists = _listsMerge(first, second);
      if (!lists &&
          !(_objectsAlone(met) &&
              _objectsAlone(first) &&
              _objectsAlone(second))) {
        return null;
      }
      // Objects are a class each, documented by then and else; lists one
      // list. Values of other kinds pass parts that do not say their kinds.
      return (
        _unionInfo(
          node,
          [
            Variant(
              thenNode ?? ifNode,
              first.copyWith(
                doc: lists || thenNode == null
                    ? Doc.none
                    : analyze(thenNode).doc,
              ),
            ),
            Variant(
              elseNode ?? ifNode,
              second.copyWith(
                doc: lists || elseNode == null
                    ? Doc.none
                    : analyze(elseNode).doc,
              ),
            ),
          ],
          !lists && restricted != null,
          null,
          readOnly: met.readOnly,
          writeOnly: met.writeOnly,
          passes: !_says(first) || !_says(second),
        ),
        unsaid,
      );
    }

    final said = _speculate(() {
      final before = {..._diagnostics.warnings};
      final parts = read();
      return parts != null && _diagnostics.warnings.every(before.contains);
    });
    if (!said) return null;
    final (info, unsaid) = read()!;
    if (unsaid) _diagnostics.warn(childAt(c, 'if'), _elseForEveryValue);
    return info.copyWith(doc: met.doc);
  }

  /// Whether the `if` of the schema at [c] admits none of the values [part]
  /// has: as [_ifAdmitsNone] says, or [part] is the empty array alone and
  /// `if` admits no empty array ([_rejectsEmpty]).
  bool _ifAdmitsNoneOf(Node node, Node c, Info part) =>
      _ifAdmitsNone(node, c, part) ||
      (part.union == null &&
          part.effectiveKinds == Kind.array &&
          _emptyOnly(part.array) &&
          _rejectsEmpty(c.child('if')));

  /// Whether [array] admits the empty array alone.
  static bool _emptyOnly(ArrayFacet? array) =>
      array != null &&
      (array.maxItems == 0 || (array.closed && array.prefix.isEmpty));

  /// Whether the schema at [node], which may admit arrays ([_ifAdmitsNone]
  /// tells where it admits none), admits no empty array: one item at least,
  /// by `minItems` or by a `contains` of it or of a schema read with it
  /// ([ArrayFacet.holders]) that asks for one or more.
  bool _rejectsEmpty(Node node) {
    final array = analyze(node).array;
    if (array == null) return false;
    return (array.minItems ?? 0) > 0 ||
        array.holders.any((h) => (countOf(h.map?['minContains']) ?? 1) > 0);
  }

  /// Whether [info], a part of an `if` / `then` / `else`, admits objects and
  /// no value of another kind but `null`, without listing them: a class, or
  /// a union of them, where the parts are told apart.
  static bool _objectsAlone(Info info) =>
      info.literals == null && info.effectiveKinds & ~Kind.nul == Kind.object;

  /// Whether [a] and [b], the parts of an `if` / `then` / `else`, are lists
  /// of one Dart list type (design: list の部分が合わさる): of the same
  /// kinds, lists alone (or `null`), one of the empty array alone, or the
  /// items one evaluates among those the other does ([_itemsAmong]).
  static bool _listsMerge(Info a, Info b) {
    bool lists(Info i) =>
        i.union == null &&
        i.literals == null &&
        i.array != null &&
        (i.effectiveKinds == Kind.array ||
            i.effectiveKinds == Kind.array | Kind.nul);
    if (!lists(a) || !lists(b) || a.effectiveKinds != b.effectiveKinds) {
      return false;
    }
    final x = a.array!;
    final y = b.array!;
    return _emptyOnly(x) ||
        _emptyOnly(y) ||
        _itemsAmong(x, y) ||
        _itemsAmong(y, x);
  }

  /// Whether the items [narrow] evaluates are among those [wide] does: of
  /// neither are items by position or values left out, and the schemas an
  /// item of [narrow] meets (or each it matches one of: [ItemsAnyOf]) are
  /// one of those [wide]'s items match one of, by location.
  static bool _itemsAmong(ArrayFacet wide, ArrayFacet narrow) {
    List<List<Node>>? alternatives(ArrayFacet f) {
      if (f.prefix.isNotEmpty || f.within.isNotEmpty || f.contains.isNotEmpty) {
        return null;
      }
      if (f.anyOf.isEmpty) return f.items.isEmpty ? null : [f.items];
      // Without items by position, each item is one of the alternatives.
      if (f.items.isNotEmpty || f.anyOf.length != 1) return null;
      return f.anyOf.single.alternatives;
    }

    bool same(List<Node> p, List<Node> q) =>
        p.length == q.length && p.every((x) => q.any((y) => y.key == x.key));
    final w = alternatives(wide);
    final n = alternatives(narrow);
    if (w == null || n == null) return false;
    return n.every((alt) => w.any((o) => same(alt, o)));
  }

  /// [met], what the schema at [node] admits, with the `if` / `then` /
  /// `else` of the schema at [c] read where its parts make one shape: the
  /// values `if` does not admit ([refuted]) are the objects with a value of
  /// one key it rejects, and the parts, each met with [met], differ in that
  /// key alone ([_oneShape]), each said by a Dart type (nothing in them is
  /// ignored with a warning). `null` where they do not. Checked without
  /// keeping what it reads.
  Info? _byProperty(Node node, Node c, Info met, ValueSet? refuted) {
    final keys = refuted?.objects;
    if (refuted == null ||
        keys == null ||
        refuted.kindsOf != Kind.object ||
        keys.present.length != 1 ||
        keys.absent.isNotEmpty) {
      return null;
    }
    final key = keys.present.single;
    if (keys.values.length != 1 || !keys.values.containsKey(key)) return null;
    final m = c.map!;
    Info? read() {
      final first = meet(node, [
        met,
        analyze(c.child('if')),
        if (m.containsKey('then')) analyze(c.child('then')),
      ]);
      final otherwise = m.containsKey('else')
          ? meet(node, [met, analyze(c.child('else'))])
          : met;
      final second = restrict(otherwise, refuted);
      if (second == null) return null;
      if (_admitsNone(second)) return first;
      if (_admitsNone(first)) return second;
      return _oneShape(first, second, key);
    }

    final said = _speculate(() {
      final before = {..._diagnostics.warnings};
      final shape = read();
      return shape != null && _diagnostics.warnings.every(before.contains);
    });
    if (!said) return null;
    return read()?.copyWith(doc: met.doc);
  }

  /// [a] and [b], the parts of an `if` / `then` / `else`, as one shape where
  /// they differ in the value of [key] alone ([_alikeBut]), [b] objects
  /// only and each admitting some: the value of [key] is one of those of
  /// each, in their order, and the key is required where both require it.
  /// `null` where they differ otherwise.
  Info? _oneShape(Info a, Info b, String key) {
    final x = a.object;
    final y = b.object;
    if (a.union != null ||
        b.union != null ||
        a.literals != null ||
        b.literals != null ||
        x == null ||
        y == null ||
        a.effectiveKinds & Kind.object == 0 ||
        b.effectiveKinds != Kind.object ||
        _keysAdmitNone(x) ||
        !_alikeBut(x, y, key)) {
      return null;
    }
    // The if declares the property, and [b] has the keys [a] has.
    final px = x.properties[key]!;
    final py = y.properties[key]!;
    return a.copyWith(
      object: ObjectFacet(
        properties: {
          ...x.properties,
          key: PropertyFacet(px.schemas, parts: [px, py]),
        },
        required: {
          for (final k in x.required)
            if (k != key || y.required.contains(key)) k,
        },
        additional: x.additional,
        unevaluated: x.unevaluated,
        closed: x.closed,
        allowed: x.allowed,
        patterns: x.patterns,
        closedBeyondPatterns: x.closedBeyondPatterns,
        hasPropertiesKeyword: x.hasPropertiesKeyword,
        forbidden: x.forbidden,
        minProperties: x.minProperties,
        minPropertiesAt: x.minPropertiesAt,
        maxProperties: x.maxProperties,
        maxPropertiesAt: x.maxPropertiesAt,
        names: x.names,
      ),
      constraint: true,
      clearAlias: true,
    );
  }

  /// Whether [a] and [b] say the same of objects but for the value of
  /// [key] and whether it is required: the same keys, closed or open alike,
  /// and the same schemas of the other properties, with nothing else said
  /// of them ([PropertyFacet.plain]).
  static bool _alikeBut(ObjectFacet a, ObjectFacet b, String key) {
    bool sameNodes(List<Node>? x, List<Node>? y) {
      if (x == null || y == null) return x == null && y == null;
      return x.length == y.length &&
          x.every((n) => y.any((o) => o.key == n.key));
    }

    bool sameKeys(Set<String>? x, Set<String>? y) {
      if (x == null || y == null) return x == null && y == null;
      return x.length == y.length && x.containsAll(y);
    }

    if (a.closed != b.closed ||
        a.closedBeyondPatterns != b.closedBeyondPatterns ||
        a.minProperties != b.minProperties ||
        a.maxProperties != b.maxProperties ||
        !sameKeys(a.allowed, b.allowed) ||
        !sameKeys(a.forbidden, b.forbidden) ||
        !sameKeys(a.required.difference({key}), b.required.difference({key})) ||
        !sameNodes(a.additional, b.additional) ||
        !sameNodes(a.unevaluated, b.unevaluated) ||
        !sameNodes(a.names, b.names) ||
        a.patterns.length != b.patterns.length ||
        !sameKeys(a.properties.keys.toSet(), b.properties.keys.toSet())) {
      return false;
    }
    for (var i = 0; i < a.patterns.length; i++) {
      final (p, s) = a.patterns[i];
      final (q, t) = b.patterns[i];
      if (p != q || s.key != t.key) return false;
    }
    for (final MapEntry(key: k, value: p) in a.properties.entries) {
      if (k == key) continue;
      final q = b.properties[k]!;
      if (!p.plain || !q.plain || !sameNodes(p.schemas, q.schemas)) {
        return false;
      }
    }
    return true;
  }

  /// Whether the `then` and `else` of the schema at [c] (that at [node], or
  /// one its `allOf` lists in it) add nothing a Dart type says to [met],
  /// what the schema at [node] admits: they say only what no Dart type says
  /// ([_boundsOnly]), and they leave the kinds and the values listed of the
  /// value and of the properties they bound as they are, `then` in the
  /// values `if` admits and `else` in those it does not ([refuted]) or,
  /// where no Dart type says those, in every value [met] has: a kind or a
  /// value of a property that only values `if` does not admit have is in
  /// each. Read without keeping what it reads.
  bool _addsNothingSaid(Node node, Node c, Info met, ValueSet? refuted) {
    final m = c.map!;
    bool unchanged(Info region, Node part) {
      final keys = _boundsOnly(
        part,
        region.effectiveKinds,
        (k) => _neverHas(region, k),
      );
      if (keys == null) return false;
      final narrowed = meet(node, [region, analyze(part)]);
      // A union's members are not compared key by key: not told.
      if (region.union != null || !_sameSaid(region, narrowed)) return false;
      // Properties bound no value of another kind.
      if (region.effectiveKinds & Kind.object == 0) return true;
      for (final key in keys) {
        final before = _valueAt(region.object, key, part);
        final after = _valueAt(narrowed.object, key, part);
        if (before == null || after == null || !_sameSaid(before, after)) {
          return false;
        }
      }
      return true;
    }

    return _speculate(() {
      if (m.containsKey('then') &&
          !unchanged(
            meet(node, [met, analyze(c.child('if'))]),
            c.child('then'),
          )) {
        return false;
      }
      if (m.containsKey('else') &&
          !unchanged(
            (refuted == null ? null : restrict(met, refuted)) ?? met,
            c.child('else'),
          )) {
        return false;
      }
      return true;
    });
  }

  /// The keys of the properties the schema [part] says something of, where
  /// it says only what no Dart type says ([_untyped]) of the value and of
  /// its properties, and anything of keys no value has ([absent]) or of
  /// kinds no value is (values of [kinds] only), which asks nothing; `null`
  /// where it says more.
  static Set<String>? _boundsOnly(
    Node part,
    int kinds,
    bool Function(String) absent,
  ) {
    if (part.value == true) return const {};
    final m = part.map;
    if (m == null) return null;
    bool untyped(String k) => _untyped.contains(k) || k.startsWith('x-');
    final keys = <String>{};
    for (final MapEntry(:key, :value) in m.entries) {
      if (untyped(key) ||
          (kinds & Kind.object == 0 && objectKeywords.contains(key)) ||
          (kinds & Kind.array == 0 && arrayKeywords.contains(key))) {
        continue;
      }
      if (key != 'properties' || value is! Map<String, Object?>) return null;
      for (final MapEntry(key: k, value: s) in value.entries) {
        if (absent(k)) continue;
        if (s != true &&
            (s is! Map<String, Object?> || !s.keys.every(untyped))) {
          return null;
        }
        keys.add(k);
      }
    }
    return keys;
  }

  /// Whether no object [info] admits has [key]: it admits no object, it
  /// leaves the key out, it is closed to others, or a `propertyNames` lists
  /// others.
  bool _neverHas(Info info, String key) {
    if (info.effectiveKinds & Kind.object == 0) return true;
    final object = info.object;
    if (object == null) return false;
    final allowed = object.allowed;
    if (object.forbidden.contains(key) ||
        (object.closed && allowed != null && !allowed.contains(key))) {
      return true;
    }
    return object.names.any((n) {
      final names = analyze(n);
      final listed = names.literals;
      return names.isNever ||
          names.effectiveKinds & Kind.string == 0 ||
          (listed != null && !listed.contains(key));
    });
  }

  /// Keywords no Dart type says: bounds, lengths, patterns and annotations.
  static const _untyped = {
    'minLength', 'maxLength', 'pattern', 'minimum', 'maximum', //
    'exclusiveMinimum', 'exclusiveMaximum', 'multipleOf', 'title',
    'description', r'$comment', 'examples', 'example', 'default', 'deprecated',
  };

  /// The value [object] gives [key]: its property's, else the one its
  /// patterns or `additionalProperties` give the key, else any value (also
  /// where there is no [object]); `null` where a pattern Dart cannot read
  /// may match the key, and where it cannot be read yet ([_readNow]). Read
  /// as at [at].
  Info? _valueAt(ObjectFacet? object, String key, Node at) {
    final o = object ?? ObjectFacet();
    final property = o.properties[key];
    if (property != null) return _readNow(() => propertyInfo(property));
    final others = othersAt(o, key);
    return others == null ? null : _readNow(() => meetNodes(at, others));
  }

  /// Whether [a] and [b] say the same kinds and list the same values: as
  /// unions, member by member.
  static bool _sameSaid(Info a, Info b) {
    final p = a.union;
    final q = b.union;
    if (p != null || q != null) {
      if (p == null || q == null || p.variants.length != q.variants.length) {
        return false;
      }
      for (var i = 0; i < p.variants.length; i++) {
        if (!_sameSaid(p.variants[i].info, q.variants[i].info)) return false;
      }
      return true;
    }
    if (a.effectiveKinds != b.effectiveKinds) return false;
    final x = a.literals;
    final y = b.literals;
    if (x == null || y == null) return x == null && y == null;
    return x.length == y.length &&
        x.every((v) => y.any((w) => jsonEquals(v, w)));
  }

  /// Whether the `if` of the schema at [c] (that at [node], or one its
  /// `allOf` lists in it) admits none of the values [met], what the schema
  /// at [node] admits, has. Values of the kinds the keywords of `if` say
  /// nothing of pass it; of the others, those it and the schema admit
  /// together, which it reads without keeping what it reads.
  bool _ifAdmitsNone(Node node, Node c, Info met) {
    final ifNode = c.child('if');
    return met.effectiveKinds & ~Kind.object & _kindsAtMost(ifNode) == 0 &&
        _speculate(() => _admitsNone(meet(node, [met, analyze(ifNode)])));
  }

  /// Whether [info] admits no value, as far as its keywords tell: it is no
  /// kind, or objects only, and a key they require admits no value.
  bool _admitsNone(Info info) {
    if (info.isNever) return true;
    final object = info.object;
    if (object == null ||
        info.union != null ||
        info.effectiveKinds != Kind.object) {
      return false;
    }
    return _keysAdmitNone(object);
  }

  /// Whether [object] admits no object, as far as its keys tell: a key it
  /// requires admits no value (one that cannot be read yet may admit one).
  bool _keysAdmitNone(ObjectFacet object) {
    for (final key in object.required) {
      final property = object.properties[key];
      if (property != null &&
          (_readNow(() => propertyInfo(property))?.isNever ?? false)) {
        return true;
      }
    }
    return false;
  }

  /// The parts of the `if` / `then` / `else` of the schema [m] at [here]
  /// that every value of [kind] it admits matches, where a Dart type says
  /// it ([_conditionalOf]): `if` and `then` where only values `if` admits
  /// can be of the kind, `else` where only the others can. They evaluate
  /// for an `unevaluatedProperties` / `unevaluatedItems` wherever a value
  /// of the kind is.
  List<Node> _conditionalParts(Node here, Map<String, Object?> m, int kind) {
    final read = _conditionalOf(here, m);
    if (read == null) return const [];
    return [
      if (read.first & kind != 0) ...[
        here.child('if'),
        if (m.containsKey('then')) here.child('then'),
      ],
      if (read.second & kind != 0 && m.containsKey('else')) here.child('else'),
    ];
  }

  /// Whether [restrict] says the values of [set] of a schema of [kinds] at
  /// most: not where it leaves the integers out of the numbers, nor where
  /// it lists values beside every value of another kind.
  static bool _restrictable(int kinds, ValueSet set) {
    if (set.isAll || set.isEmpty) return true;
    final listed = set.values.any((v) => Kind.of(v) & kinds != 0);
    if (listed &&
        (kinds & set.kinds != 0 ||
            (set.arrays != null && kinds & Kind.array != 0) ||
            (set.objects != null && kinds & Kind.object != 0))) {
      return false;
    }
    return kinds & Kind.number != Kind.number ||
        kinds & set.kinds & Kind.number != Kind.fraction;
  }

  /// [s], what the schema at [node] admits by its other keywords, with its
  /// `if` / `then` / `else` read as [read] says ([_conditionalOf]): where
  /// `if` admits the value, it meets `if` and `then`; where it does not, it
  /// meets `else`, of the values [_Conditional.refuted] has: one part admits
  /// a value at most then. A part whose keywords make it no kind stays: a
  /// schema met with it that says others passes them. Each part is
  /// documented by `then` and `else`, the whole by the schema; one part
  /// left by the schema, the member of its union the part leaves, and then
  /// its `then` or `else`. `if` documents nothing. Where no Dart type says
  /// the values `if` does not admit of what the schema admits ([restrict]):
  /// `null`, which leaves it to be read where more is known ([_decide]).
  Info? _conditional(
    Node node,
    Map<String, Object?> m,
    Info s,
    _Conditional read,
  ) {
    final ifNode = node.child('if');
    final thenNode = m.containsKey('then') ? node.child('then') : null;
    final elseNode = m.containsKey('else') ? node.child('else') : null;
    final thenInfo = thenNode == null ? null : analyze(thenNode);
    final elseInfo = elseNode == null ? null : analyze(elseNode);
    final thenDoc = thenInfo?.doc ?? Doc.none;
    final elseDoc = elseInfo?.doc ?? Doc.none;
    var first = _withoutPassedNots(
      node,
      meet(node, [
        s,
        analyze(ifNode).copyWith(doc: Doc.none),
        ?thenInfo?.copyWith(doc: Doc.none),
      ]),
      [ifNode, ?thenNode],
    );
    final firstWhole = first.doc.orElse(thenDoc);
    first = first.copyWith(doc: thenDoc);
    if (thenNode != null) first = _readIn(node, first, thenNode);
    final otherwise = elseInfo == null
        ? s
        : _withoutPassedNots(
            node,
            meet(node, [s, elseInfo.copyWith(doc: Doc.none)]),
            [elseNode!],
          );
    final refuted = read.refuted;
    final restricted = refuted == null ? null : restrict(otherwise, refuted);
    if (refuted != null && restricted == null) return null;
    final secondWhole = (restricted ?? otherwise).doc.orElse(elseDoc);
    var second = (restricted ?? otherwise).copyWith(doc: elseDoc);
    if (elseNode != null) second = _readIn(node, second, elseNode);
    final keepsFirst = !first.isNever || !_says(first);
    final variants = [
      if (keepsFirst) Variant(thenNode ?? ifNode, first),
      if (!second.isNever || !_says(second))
        Variant(elseNode ?? ifNode, second),
    ];
    if (variants.isEmpty) {
      return Info(
        node: node,
        kinds: 0,
        said: true,
        doc: s.doc,
        readOnly: s.readOnly,
        writeOnly: s.writeOnly,
        constraint: true,
      );
    }
    if (variants.length == 1) {
      final single = variants.single.info;
      return single.copyWith(
        doc: (keepsFirst ? firstWhole : secondWhole).orElse(single.doc),
      );
    }
    return _unionInfo(
      node,
      variants,
      restricted != null,
      null,
      doc: s.doc,
      readOnly: s.readOnly,
      writeOnly: s.writeOnly,
      passes: variants.any((v) => !_says(v.info)),
    );
  }

  /// [part], a part of the `if` / `then` / `else` of the schema at [node]
  /// met with what the schema admits, with the `if` / `then` / `else` the
  /// schema at [at] (its `then` or `else`) ignores alone read where [part]
  /// decides them ([_readDecided]).
  Info _readIn(Node node, Info part, Node at) {
    final unread = _unread[cacheKey(document.enter(at))];
    if (unread == null) return part;
    return _readDecided(node, part, unread).$1;
  }

  /// [info], the schema its parts met make, as the schemas it is met with
  /// see it: its `unevaluatedProperties` types the keys none of them
  /// evaluates (`ObjectFacet.evaluatedBy`) and its `unevaluatedItems` the
  /// items (`ArrayFacet.evaluated`), in each member of a union; one that
  /// admits no object left is none.
  Info _evaluated(Info info) {
    final union = info.union;
    if (union != null) {
      var kept = <Variant>[];
      var same = true;
      for (final v in union.variants) {
        final e = _evaluated(v.info);
        same = same && identical(e, v.info);
        if (!e.isNever) kept.add(Variant(v.member, e, keys: v.keys));
      }
      if (same) return info;
      // Members of an anyOf the unevaluatedItems around them makes alike
      // (the contains of each evaluate for the others too) are one.
      if (!union.exactlyOne) kept = _alike(kept);
      if (kept.isEmpty) {
        return Info(
          node: info.node,
          kinds: 0,
          said: true,
          constraint: true,
          doc: info.doc,
        );
      }
      if (kept.length == 1) {
        return kept.single.info.copyWith(
          doc: info.doc.orElse(kept.single.info.doc),
          readOnly: info.readOnly || kept.single.info.readOnly,
          writeOnly: info.writeOnly || kept.single.info.writeOnly,
        );
      }
      return _unionInfo(
        info.node,
        kept,
        union.exactlyOne,
        union.discriminator,
        doc: info.doc,
        readOnly: info.readOnly,
        writeOnly: info.writeOnly,
        passes: union.passes,
      ).copyWith(meets: info.meets);
    }
    if (info.array case final array? when array.unevaluated != null) {
      info = _counted(
        info.copyWith(array: _evaluatedArray(array), meets: info.meets),
      );
    }
    final object = info.object;
    final unevaluated = object?.unevaluated;
    if (object == null || unevaluated == null) return info;
    final evaluated = object.evaluatedBy(unevaluated);
    if (!_noObject(evaluated)) {
      return info.copyWith(object: evaluated, meets: info.meets);
    }
    final (:kinds, :said, :implied, :keyed) = _withoutObjects(
      info.kinds,
      info.said,
      info.implied,
      info.keyed,
    );
    return info.copyWith(
      kinds: kinds,
      said: said,
      implied: implied,
      keyed: keyed,
      object: evaluated,
      meets: info.meets,
    );
  }

  /// [a], the array facet of a schema whose parts are met, as the schemas
  /// it is met with see it: its `unevaluatedItems` types the items past
  /// those its parts evaluate, each of which matches it or a `contains`
  /// that evaluates it (`ItemsAnyOf`). Where one `contains` alone evaluates
  /// them and the keyword admits none, they match that `contains`, and
  /// where the `contains` is one of the schema's (not another `anyOf`
  /// member's) and whether each item before them matches it is told, its
  /// `minContains` and `maxContains` bound the length (kanagata's
  /// `unevaluatedItems`). The facet evaluates every item then: the
  /// `contains` it has are nothing to an `unevaluatedItems` around it, and
  /// those the keyword says are no warning.
  ArrayFacet _evaluatedArray(ArrayFacet a) {
    final schemas = a.unevaluated!;
    var items = a.items;
    var closed = a.closed;
    var minItems = a.minItems;
    var maxItems = a.maxItems;
    var contains = a.contains;
    var anyOf = a.anyOf;
    if (schemas.isNotEmpty && !a.evaluatesAll) {
      final none = schemas.any((s) => s.value == false);
      final holders = _inDocumentOrder(
        ArrayFacet.joinNodes(a.holders, a.branchHolders),
      );
      if (holders.isEmpty) {
        if (none) {
          closed = true;
        } else {
          items = schemas;
        }
      } else if (none && holders.length == 1) {
        final h = holders.single;
        final c = h.child('contains');
        items = [c];
        final marks = a.holders.any((x) => x.key == h.key)
            ? _itemMarks(a.prefix, c)
            : null;
        if (marks != null) {
          final m = h.map!;
          final (lo, hi) = _containsCount(
            marks,
            countOf(m['minContains']) ?? 1,
            countOf(m['maxContains']),
          );
          if (minItems == null || lo > minItems) minItems = lo;
          if (hi != null && (maxItems == null || hi < maxItems)) maxItems = hi;
        }
        // Said, it asks for no item at one place.
        if (a.said.contains(c.key)) contains = _withoutKeys(contains, {c.key});
      } else {
        anyOf = [
          ...anyOf,
          ItemsAnyOf(a.prefix.length, [
            for (final h in holders) [h.child('contains')],
            if (!none) schemas,
          ]),
        ];
      }
    }
    return ArrayFacet(
      items: items,
      prefix: a.prefix,
      closed: closed,
      evaluatesRest: true,
      unsaid: _withoutKeys(a.unsaid, a.said),
      anyOf: anyOf,
      minItems: minItems,
      maxItems: maxItems,
      contains: contains,
      within: a.within,
      matchless: a.matchless,
    );
  }

  /// [nodes] but those whose key is one of [keys].
  static List<Node> _withoutKeys(List<Node> nodes, Set<String> keys) => [
    for (final n in nodes)
      if (!keys.contains(n.key)) n,
  ];

  /// [variants], members of an anyOf, with those that admit the same arrays
  /// as one before them left out: their `contains` with no Dart type left
  /// for that one to warn of.
  static List<Variant> _alike(List<Variant> variants) {
    final out = <Variant>[];
    for (final v in variants) {
      final i = out.indexWhere((o) => _sameArrays(o.info, v.info));
      if (i < 0) {
        out.add(v);
        continue;
      }
      final o = out[i];
      out[i] = Variant(
        o.member,
        o.info.copyWith(
          array: o.info.array!.withHoldersOf(v.info.array!),
          meets: o.info.meets,
        ),
        keys: o.keys,
      );
    }
    return out;
  }

  /// Whether [a] and [b] are arrays alone that say the same of them.
  static bool _sameArrays(Info a, Info b) {
    if (a.union != null ||
        b.union != null ||
        a.alias != null ||
        b.alias != null ||
        a.object != null ||
        b.object != null ||
        a.literals != null ||
        b.literals != null ||
        a.admits != null ||
        b.admits != null ||
        a.kinds != b.kinds ||
        a.said != b.said ||
        a.implied != b.implied ||
        a.keyed != b.keyed ||
        a.doubleFormat != b.doubleFormat ||
        a.binary != b.binary ||
        a.readOnly != b.readOnly ||
        a.writeOnly != b.writeOnly) {
      return false;
    }
    final x = a.array;
    final y = b.array;
    if (x == null ||
        y == null ||
        x.unevaluated != null ||
        y.unevaluated != null ||
        x.closed != y.closed ||
        x.evaluatesRest != y.evaluatesRest ||
        x.minItems != y.minItems ||
        x.maxItems != y.maxItems ||
        x.matchless != y.matchless ||
        x.prefix.length != y.prefix.length ||
        x.anyOf.length != y.anyOf.length ||
        // What a `maxContains: 0` leaves of the items is not compared.
        x.within.isNotEmpty ||
        y.within.isNotEmpty) {
      return false;
    }
    return _itemSchemas(x) == _itemSchemas(y);
  }

  /// The item schemas of [array], by key, as one text: its `items`, its
  /// `contains`, each position of its `prefixItems`, and each
  /// [ItemsAnyOf] with where it starts.
  static String _itemSchemas(ArrayFacet array) {
    String keys(List<Node> nodes) => nodes.map((n) => n.key).join(' & ');
    return [
      keys(array.items),
      keys(array.contains),
      for (final p in array.prefix) keys(p),
      for (final o in array.anyOf)
        '${o.from}: ${o.alternatives.map(keys).join(' | ')}',
    ].join(' / ');
  }

  /// [nodes] in document order: the same however they were gathered.
  List<Node> _inDocumentOrder(List<Node> nodes) {
    if (nodes.length < 2) return nodes;
    return [...nodes]..sort(
      (a, b) => comparePlaces(document.placeOf(a.at), document.placeOf(b.at)),
    );
  }

  /// What the `$dynamicRef` [ref] in the schema at [node] reaches, read in
  /// its own resource ([_dynamicReach]).
  Node dynamicReach(Node node, String ref) =>
      _dynamicReach(document.enter(node), ref).node;

  /// What the `$dynamicRef` [ref] in the schema at [node] reaches: what a
  /// `$ref` would, but where that is a `$dynamicAnchor`, the one of that
  /// name in the outermost resource the value is reached through.
  Located _dynamicReach(Node node, String ref) {
    var found = document.locate(node, ref);
    if (document.isDynamicAnchor(found.uri)) {
      final outer = document.dynamicTarget(found.fragment, node.scope);
      if (outer != null) found = document.locate(node, outer);
    }
    return found;
  }

  /// The kinds a schema is, for the members of its `oneOf` / `anyOf` whose
  /// keywords make them some kinds only: those its other [parts] say
  /// (`type`, `const` / `enum`, its own, its `allOf` members' and its
  /// targets'), else those every member of one of its unions says
  /// ([unions]), else those its keywords and its typeless members' make it,
  /// where objects or arrays are among them; none otherwise (kanagata's
  /// `widen`).
  static int _schemaKinds(List<Info> parts, List<List<Variant>> unions) {
    final said = _saidKinds(parts);
    if (said != null) return said;
    int? members;
    for (final variants in unions) {
      if (variants.isNotEmpty && variants.every((v) => _says(v.info))) {
        members =
            (members ?? Kind.all) &
            variants.fold(0, (k, v) => k | v.info.effectiveKinds);
      }
    }
    if (members != null) return members;
    var keyed = 0;
    for (final p in parts) {
      keyed |= _keyedOf(p);
    }
    for (final variants in unions) {
      for (final v in variants) {
        if (!_says(v.info)) keyed |= _keyedOf(v.info);
      }
    }
    return keyed & (Kind.object | Kind.array) != 0 ? keyed : 0;
  }

  /// [v] with only the values of [kinds] (see [restrict]).
  Variant _ofKinds(Variant v, int kinds) {
    final r = restrict(v.info, ValueSet(kinds: kinds));
    if (r == null || identical(r, v.info)) return v;
    return Variant(v.member, r, keys: v.keys);
  }

  /// The kinds [parts] say together: those of each that says its kinds;
  /// `null` where none does.
  static int? _saidKinds(Iterable<Info> parts) {
    int? kinds;
    for (final p in parts) {
      if (_says(p)) kinds = (kinds ?? Kind.all) & p.effectiveKinds;
    }
    return kinds;
  }

  /// Whether [info] says its kinds: `type`, `const` / `enum` in it, or a
  /// union whose values of other kinds do not pass it.
  static bool _says(Info info) {
    final union = info.union;
    return union == null ? info.said : !union.passes;
  }

  /// The kinds the keywords of [info], which says none, make it.
  static int _keyedOf(Info info) =>
      info.union == null ? info.keyed : info.effectiveKinds;

  /// [v], a member of a `oneOf` / `anyOf` whose keywords make it some kinds
  /// only, with the values of the other kinds the schema is ([kinds]) beside
  /// it: they pass it, as its keywords ask nothing of them (kanagata's
  /// `passing`). The member stays as it is, a reference among them.
  List<Variant> _passing(Variant v, int kinds, Node within) {
    final info = v.info;
    if (_says(info) || kinds == 0) return [v];
    final passing = info.union == null ? info.kinds : Kind.all;
    var added = kinds & passing & ~info.effectiveKinds;
    // Not null where the member's other keywords reject it (a oneOf of two
    // members that pass it).
    if (added & Kind.nul != 0 && refuter.acceptsAt(v.member, null) == false) {
      added &= ~Kind.nul;
    }
    if (added == 0) return [v];
    // Without the values the member's not lists of those kinds.
    final part = _leavePassedOut(
      within,
      Info(node: v.member, kinds: added, said: true, constraint: true),
      _passedNotsOf(v.member),
    ).$1;
    if (part.isNever) return [v];
    return [v, Variant(v.member, part)];
  }

  /// oneOf admits a value only one member admits, so a value two members
  /// list (`enum`, `const`) is in neither: it is left out of the members
  /// that list it. One that admits it by its kind (`string` for `"a"`)
  /// keeps it, as a Dart type cannot leave it out; `boolean` lists `true`
  /// and `false` where another member lists one of them, and a member whose
  /// one object is `{}` (closed to every key, or `maxProperties: 0`) lists
  /// it, a member of no object where that is left out. A member counts a
  /// value only where its keywords decide it admits it
  /// (`Refuter.acceptsAt`). `null` is left to `Lowering`, which counts the
  /// members admitting it the same way.
  List<Variant> _shared(List<Variant> variants) {
    List<Object?> listedBy(Info info) {
      final union = info.union;
      if (union != null) {
        return [for (final v in union.variants) ...listedBy(v.info)];
      }
      return [for (final v in info.literals ?? const <Object?>[]) ?v];
    }

    final lists = [for (final v in variants) listedBy(v.info)];
    final expanded = List.filled(variants.length, false);
    if (lists.any((l) => l.any((v) => v is bool))) {
      for (var i = 0; i < variants.length; i++) {
        final info = variants[i].info;
        if (info.literals == null &&
            info.union == null &&
            info.effectiveKinds & ~Kind.nul == Kind.boolean) {
          lists[i] = const [true, false];
          expanded[i] = true;
        }
      }
    }
    // The members whose one object is the empty one.
    final empty = [
      for (final v in variants)
        v.info.literals == null &&
            v.info.union == null &&
            v.info.effectiveKinds & ~Kind.nul == Kind.object &&
            _emptyObjectOnly(v.info.object),
    ];
    if (empty.contains(true)) {
      for (var i = 0; i < variants.length; i++) {
        if (empty[i]) lists[i] = const [<String, Object?>{}];
      }
    }
    // A member counts a value only where its keywords say it admits it: its
    // type admits more where one of them is ignored (an `if`).
    final twice = <Object?>[];
    for (final list in lists) {
      for (final value in list) {
        if (twice.any((w) => jsonEquals(w, value))) continue;
        var count = 0;
        for (var i = 0; i < lists.length; i++) {
          if (lists[i].any((w) => jsonEquals(w, value)) &&
              refuter.acceptsAt(variants[i].member, value) == true) {
            count++;
          }
        }
        if (count > 1) twice.add(value);
      }
    }
    if (twice.isEmpty) return variants;
    bool dropped(Object? value) => twice.any((w) => jsonEquals(w, value));
    return [
      for (var i = 0; i < variants.length; i++)
        if (!lists[i].any(dropped))
          variants[i]
        else if (empty[i])
          // Of no object, null is all it may admit.
          if (variants[i].info.admitsNull)
            Variant(
              variants[i].member,
              Info(
                node: variants[i].member,
                kinds: Kind.nul,
                said: true,
                literals: const [null],
                constraint: true,
              ),
              keys: variants[i].keys,
            )
          else
            Variant(
              variants[i].member,
              Info(
                node: variants[i].member,
                kinds: 0,
                said: true,
                constraint: true,
              ),
            )
        else
          Variant(
            variants[i].member,
            expanded[i]
                ? variants[i].info.copyWith(
                    literals: [
                      for (final v in const [true, false])
                        if (!dropped(v)) v,
                      if (variants[i].info.admitsNull) null,
                    ],
                    clearAlias: true,
                  )
                : _leaving(variants[i].info, dropped),
            keys: variants[i].keys,
          ),
    ];
  }

  /// [info], what the schema at [node] admits, without the variants of its
  /// `oneOf` whose every value another member admits, where a Dart type says
  /// what that member does not admit ([Refuter.refuted]) of what the variant
  /// does ([restrict]): such a value matches two members. The others are
  /// left without those values, where a Dart type says them.
  Info _excluded(Node node, Info info) {
    final union = info.union;
    if (union == null ||
        !union.exactlyOne ||
        !union.variants.every(
          (v) => v.member.key.startsWith('${node.key}/oneOf/'),
        )) {
      return info;
    }
    final dropped = [
      for (final v in union.variants)
        if (_inOthers(node, v, union.variants)) v,
    ];
    if (dropped.isEmpty) return info;
    // A value of one left out is in another too: in neither, where a Dart
    // type leaves it out of that other.
    final kept = <Variant>[];
    for (final v in union.variants) {
      if (dropped.contains(v)) continue;
      var left = v.info;
      for (final d in dropped) {
        final set = refuter.refuted(d.member, [node]);
        final narrowed = set == null ? null : restrict(left, set);
        if (narrowed != null) {
          left = narrowed;
        } else if (left.admitsNull &&
            refuter.acceptsAt(d.member, null) == true) {
          // Where no Dart type says the rest, null still is in two.
          left = _withoutNull(left);
        }
      }
      if (!left.isNever) kept.add(Variant(v.member, left, keys: v.keys));
    }
    return _partsLeft(
      info.node,
      info,
      kept,
      true,
      union.discriminator,
      passes: union.passes,
    );
  }

  /// Whether every value of [v] another of [variants] admits too, where a
  /// Dart type says what those others do not admit ([_excluded]); not of one
  /// that asks only keys ([Variant.keys]), some of them those another of
  /// the same values asks, which the type of the union leaves out by them.
  bool _inOthers(Node node, Variant v, List<Variant> variants) {
    // One that asks only keys, of which another of the same values asks
    // some, is left out by them as the type of the union is made, which
    // tells the others from it.
    final keys = v.keys;
    if (keys != null &&
        variants.any(
          (w) =>
              w.member.key != v.member.key &&
              w.keys != null &&
              w.keys!.beside == keys.beside &&
              w.keys!.names.every(keys.names.contains),
        )) {
      return false;
    }
    var info = v.info;
    for (final other in variants) {
      if (other.member.key == v.member.key) continue;
      final left = refuter.refuted(other.member, [node]);
      if (left == null) continue;
      info = restrict(info, left) ?? info;
      if (info.isNever) return true;
    }
    return false;
  }

  /// Whether the one object [object] admits is `{}`: it requires no key and
  /// admits none, closed to every key without patterns, or by
  /// `maxProperties: 0`.
  static bool _emptyObjectOnly(ObjectFacet? object) =>
      object != null &&
      object.required.isEmpty &&
      (object.maxProperties == 0 ||
          (object.closed &&
              (object.allowed?.isEmpty ?? true) &&
              object.patterns.isEmpty));

  /// [info] without the listed values [dropped] says.
  Info _leaving(Info info, bool Function(Object? value) dropped) {
    final union = info.union;
    if (union != null) {
      final kept = <Variant>[];
      for (final v in union.variants) {
        final left = _leaving(v.info, dropped);
        if (!left.isNever) kept.add(Variant(v.member, left, keys: v.keys));
      }
      if (kept.isEmpty) {
        return Info(node: info.node, kinds: 0, said: true, constraint: true);
      }
      if (kept.length == 1) {
        return kept.single.info.copyWith(
          doc: info.doc.orElse(kept.single.info.doc),
        );
      }
      return _unionInfo(
        info.node,
        kept,
        union.exactlyOne,
        union.discriminator,
        doc: info.doc,
        readOnly: info.readOnly,
        writeOnly: info.writeOnly,
        passes: union.passes,
      );
    }
    final literals = info.literals;
    if (literals == null) return info;
    final left = [
      for (final v in literals)
        if (v == null || !dropped(v)) v,
    ];
    if (left.isEmpty) {
      return Info(node: info.node, kinds: 0, said: true, constraint: true);
    }
    return info.copyWith(literals: left, clearAlias: true);
  }

  /// The schemas the references in the schema at [node] reach: its `$ref`'s
  /// and, in 3.1 and 3.2, its `$dynamicRef`'s, from where [node] is reached.
  List<Node> _targets(Node node) {
    final m = node.map;
    if (m == null) return const [];
    return [
      if (m[r'$ref'] case final String ref) document.resolve(node, ref),
      if (_version.isJsonSchema)
        if (m[r'$dynamicRef'] case final String ref)
          _dynamicReach(node, ref).node,
    ];
  }

  /// The keys the `oneOf` member at [node] asks for, where that is all it
  /// asks ([Variant.keys]): of every value ([_keysOnly], with the properties
  /// [declared] beside the `oneOf`), or, in 3.1 and 3.2, of the values of
  /// the one `$ref` or `$dynamicRef` beside them, with annotations at most
  /// (`{$ref: Lookup, required: [id]}`).
  MemberKeys? _memberKeys(Node node, Map<String, Object?>? declared) {
    final keys = _keysOnly(node, const {}, declared);
    if (keys != null) return MemberKeys(keys);
    final m = node.map;
    final targets = _targets(node);
    if (m == null || !_version.isJsonSchema || targets.length != 1) {
      return null;
    }
    final asksKeys = m.keys.every(
      (k) =>
          k == r'$ref' ||
          k == r'$dynamicRef' ||
          k == 'required' ||
          _saysNothing(m, k),
    );
    if (!asksKeys) return null;
    final required = m['required'];
    return MemberKeys(
      {
        if (required is List<Object?>)
          for (final key in required)
            if (key is String) key,
      }.toList(),
      beside: targets.single.key,
    );
  }

  /// The keys the schema at [node] requires, when that is all it asks of
  /// an object: `required` (none for an empty one), `type: object` and
  /// properties that admit any value or restate the property [declared]
  /// beside the `oneOf`, with annotations and keywords for strings, numbers
  /// and arrays, an object with one of them at least; a `$ref` or
  /// `$dynamicRef`, with annotations at most (anything next to a 3.0
  /// `$ref`), to such a schema; or in 3.1 and 3.2, such keywords next to
  /// references to such schemas, which require their keys too. A schema
  /// reached again on the way ([seen]) is none.
  List<String>? _keysOnly(
    Node node,
    Set<String> seen, [
    Map<String, Object?>? declared,
  ]) {
    final m = node.map;
    if (m == null || seen.contains(node.key)) return null;
    final path = {...seen, node.key};
    final targets = _targets(node);
    List<String>? reached() {
      final keys = <String>[];
      for (final target in targets) {
        final more = _keysOnly(target, path);
        if (more == null) return null;
        keys.addAll(more);
      }
      return keys;
    }

    // In 3.0 the keywords next to $ref are ignored.
    if (targets.isNotEmpty && !_version.isJsonSchema) return reached();
    final propertiesNode = node.child('properties');
    final otherKinds = {
      ..._stringKeywords,
      ..._numberKeywords,
      ..._arrayTyping(m),
      ..._arrayAsking(m),
    };
    final allowed = m.entries.every((e) {
      final k = e.key;
      final x = e.value;
      return k == r'$ref' ||
          k == r'$dynamicRef' ||
          k == 'required' ||
          _saysNothing(m, k) ||
          otherKinds.contains(k) ||
          (k == 'type' && x == 'object') ||
          (k == 'properties' &&
              x is Map<String, Object?> &&
              x.keys.every(
                (key) =>
                    _admitsAnyValue(propertiesNode.child(key), const {}) ||
                    _restates(x[key], declared?[key]),
              ));
    });
    final keys = allowed ? reached() : null;
    // Annotations alone admit every value, not only objects.
    final object =
        targets.isNotEmpty ||
        m.containsKey('required') ||
        m.containsKey('type') ||
        m.containsKey('properties');
    if (keys == null || !object) return null;
    final required = m['required'];
    return {
      ...keys,
      if (required is List<Object?>)
        for (final key in required)
          if (key is String) key,
    }.toList();
  }

  /// Whether the schema at [node] admits every value: `true`, annotations
  /// alone, or a `$ref` or `$dynamicRef` to such a schema next to them (next
  /// to anything, for a 3.0 `$ref`).
  bool _admitsAnyValue(Node node, Set<String> seen) {
    if (node.value == true) return true;
    final m = node.map;
    if (m == null || seen.contains(node.key)) return false;
    final readsSiblings = m[r'$ref'] is! String || _version.isJsonSchema;
    if (readsSiblings &&
        !m.keys.every(
          (k) => k == r'$ref' || k == r'$dynamicRef' || _saysNothing(m, k),
        )) {
      return false;
    }
    final path = {...seen, node.key};
    return _targets(node).every((t) => _admitsAnyValue(t, path));
  }

  /// Whether keyword [k] of the schema [m] says nothing for [_keysOnly]: an
  /// annotation in kanagata's narrow sense, no keyword of a 3.0 Schema
  /// Object, or an `if`, `then` or `else` alone ([Refuter.lone]).
  bool _saysNothing(Map<String, Object?> m, String k) =>
      _isPlainAnnotation(k) || !refuter.defines(k) || Refuter.lone(m, k);

  /// Whether a property schema of a `oneOf` member asks nothing its
  /// declaration beside the `oneOf` ([declared]) does not: the same
  /// keywords with equal values, annotations aside.
  bool _restates(Object? schema, Object? declared) {
    if (schema is! Map<String, Object?> || declared is! Map<String, Object?>) {
      return false;
    }
    bool within(Map<String, Object?> a, Map<String, Object?> b) => a.keys
        .where((k) => !_saysNothing(a, k))
        .every((k) => b.containsKey(k) && jsonEquals(a[k], b[k]));
    return within(schema, declared) && within(declared, schema);
  }

  /// The union of [variants], documented by [doc], and by the one variant
  /// that admits a value but `null` where [doc] lacks something.
  Info _unionInfo(
    Node node,
    List<Variant> variants,
    bool exactlyOne,
    Discriminator? discriminator, {
    Doc doc = Doc.none,
    bool readOnly = false,
    bool writeOnly = false,
    bool passes = false,
    bool ofKinds = false,
  }) {
    final valued = [
      for (final v in variants)
        if (v.info.effectiveKinds & ~Kind.nul != 0) v,
    ];
    return Info(
      node: node,
      kinds: variants.fold(0, (k, v) => k | v.info.effectiveKinds),
      said: true,
      union: UnionFacet(
        variants,
        exactlyOne: exactlyOne,
        discriminator: discriminator,
        passes: passes,
        ofKinds: ofKinds,
      ),
      doc: valued.length == 1 ? doc.orElse(valued.single.info.doc) : doc,
      readOnly: readOnly,
      writeOnly: writeOnly,
      constraint: true,
    );
  }

  /// What the reference at [site] to [target] admits: the target, by name
  /// (an alias), where it admits what it admits read from the document;
  /// written out here where a `$dynamicRef` in it reaches another
  /// `$dynamicAnchor` from here.
  Info _reference(Node site, Located target) {
    // What the target says of itself (its title, description, default)
    // documents its type, not what refers to it.
    final info = analyze(target.node).copyWith(doc: Doc.none);
    if (document.rescoped(site, target)) return info;
    return info.copyWith(alias: target.node, constraint: true);
  }

  Info _addNull(Info info) {
    final literals = info.literals;
    if (info.union != null) {
      final variants = info.union!.variants;
      if (variants.any((v) => v.info.admitsNull)) return info;
      return _unionInfo(
        info.node,
        [
          ...variants,
          Variant(
            info.node,
            Info(
              node: info.node,
              kinds: Kind.nul,
              said: true,
              constraint: true,
            ),
          ),
        ],
        info.union!.exactlyOne,
        info.union!.discriminator,
        doc: info.doc,
        readOnly: info.readOnly,
        writeOnly: info.writeOnly,
        passes: info.union!.passes,
      ).copyWith(alias: info.alias, clearAlias: info.alias == null);
    }
    return info.copyWith(
      kinds: info.effectiveKinds | Kind.nul,
      said: true,
      literals: literals == null || literals.contains(null)
          ? literals
          : [...literals, null],
      constraint: true,
    );
  }

  /// The `discriminator` of the schema [m] at [node], which OpenAPI requires
  /// to be an object with a string `propertyName` and a `mapping` of
  /// strings, each reaching a schema: an error where it is not.
  Discriminator? _discriminator(Node node, Map<String, Object?> m) {
    if (!m.containsKey('discriminator')) return null;
    final at = node.child('discriminator');
    final d = m['discriminator'];
    if (d is! Map<String, Object?>) {
      throw GenerateError(at.at, 'discriminator must be an object');
    }
    if (!d.containsKey('propertyName')) {
      throw GenerateError(at.at, 'a discriminator must have a propertyName');
    }
    final name = d['propertyName'];
    if (name is! String) {
      throw GenerateError(
        at.child('propertyName').at,
        'propertyName must be a string',
      );
    }
    final mapping = <String, Node>{};
    if (d.containsKey('mapping')) {
      final mappingNode = at.child('mapping');
      final raw = d['mapping'];
      if (raw is! Map<String, Object?>) {
        throw GenerateError(mappingNode.at, 'mapping must be an object');
      }
      for (final entry in raw.entries) {
        final target = entry.value;
        final entryNode = mappingNode.child(entry.key);
        if (target is! String) {
          throw GenerateError(entryNode.at, 'a mapping value must be a string');
        }
        // A plain name is a component's; anything else a URI reference.
        final ref = RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(target)
            ? '#/components/schemas/$target'
            : target;
        mapping[entry.key] = document.resolve(entryNode, ref);
      }
    }
    return Discriminator(name, mapping, at.at);
  }

  /// The values the keywords of a schema of strings alone, or of numbers
  /// alone, fix ([m], of the [kinds] its `type` says), where it lists none:
  /// `""` where `maxLength` is 0, or else the texts of a `pattern` of fixed
  /// text ([fixedTexts]); the one number its bounds and `multipleOf` admit
  /// ([onlyNumber]). With `null` where it admits `null`; each where [node]
  /// is. `null` where they fix none.
  List<(Object?, Node)>? _fixed(Node node, Map<String, Object?> m, int kinds) {
    final values = switch (kinds & ~Kind.nul) {
      Kind.string when countOf(m['maxLength']) == 0 => [''],
      Kind.string => switch (m['pattern']) {
        final String pattern => fixedTexts(pattern),
        _ => null,
      },
      Kind.integer || Kind.number => switch (onlyNumber(
        m,
        _version,
        integers: kinds & Kind.fraction == 0,
      )) {
        final number? => [number],
        null => null,
      },
      _ => null,
    };
    if (values == null) return null;
    return [
      for (final v in values) (v, node),
      if (kinds & Kind.nul != 0) (null, node),
    ];
  }

  /// The schema's own keywords: everything but `$ref`, `allOf`, `oneOf`,
  /// `anyOf`.
  Info _own(Node node, Map<String, Object?> m) {
    var constraint = false;
    var kinds = Kind.all;
    var said = false;
    // A type JSON Schema does not have admits every value: `type` says
    // every kind then.
    final type = m['type'];
    if (type is String) {
      kinds = Kind.named(type) ?? Kind.all;
      said = true;
      constraint = true;
    } else if (type is List<Object?>) {
      var k = 0;
      for (final t in type) {
        k |= (t is String ? Kind.named(t) : null) ?? Kind.all;
      }
      kinds = k;
      said = true;
      constraint = true;
    }
    if (!_version.isJsonSchema && said && m['nullable'] == true) {
      kinds |= Kind.nul;
    }
    final typed = said ? kinds : Kind.all;

    // The values it lists, each with where it is.
    List<(Object?, Node)>? listed;
    final enumValues = m['enum'];
    if (enumValues is List<Object?>) {
      final at = node.child('enum');
      listed = [
        for (var i = 0; i < enumValues.length; i++)
          (enumValues[i], at.child('$i')),
      ];
    }
    if (_version.isJsonSchema && m.containsKey('const')) {
      final c = m['const'];
      listed = listed == null
          ? [(c, node.child('const'))]
          : [
              for (final entry in listed)
                if (jsonEquals(entry.$1, c)) entry,
            ];
    }
    listed ??= _fixed(node, m, kinds);
    List<Object?>? literals;
    if (listed != null) {
      final admits = admitting(m, _version);
      listed = [
        for (final entry in listed)
          if (Kind.of(entry.$1) & kinds != 0 && admits(entry.$1)) entry,
      ];
      var k = 0;
      for (final (v, _) in listed) {
        k |= Kind.of(v);
      }
      // Integral doubles are integers where it lists no fraction: 1.0 is 1.
      final integers = kinds & k & Kind.fraction == 0;
      literals = [];
      k = 0;
      for (final (v, at) in listed) {
        if (inexact(v) ||
            (integers &&
                v is double &&
                (v < -9223372036854775808.0 || v >= 9223372036854775808.0))) {
          // A double past the int range is an integer: written as one.
          final text = v is double ? BigInt.from(v) : jsonText(v);
          final what = v is List<Object?> || v is Map<String, Object?>
              ? 'value'
              : integers
              ? 'int'
              : 'number';
          _diagnostics.warn(at.at, '$text is left out: no Dart $what holds it');
          continue;
        }
        literals.add(integers && v is double ? v.toInt() : v);
        k |= Kind.of(v);
      }
      kinds &= k;
      said = true;
      constraint = true;
    }

    // A kind whose values its bounds all reject is not there: of numbers
    // the integers alone where those are all its numbers.
    final pass = passing(m, _version);
    final rejected =
        (pass.strings ? 0 : Kind.string) |
        (pass.numbers ? 0 : Kind.number) |
        (pass.integers || kinds & Kind.number != Kind.integer
            ? 0
            : Kind.integer);
    if (kinds & rejected != 0) {
      kinds &= ~rejected;
      constraint = true;
    }

    // The keywords that make a value without `type` an object or an array,
    // as `type` would; the others of those kinds ask only of values of it.
    final objectTyping =
        _objectTyping(m).any(m.containsKey) ||
        _unevaluated(m, 'unevaluatedProperties') != null;
    final objectAsking = objectTyping || _objectAsking(m).any(m.containsKey);
    final arrayTyping =
        _arrayTyping(m).any(m.containsKey) ||
        _unevaluated(m, 'unevaluatedItems') != null;
    final arrayAsking = arrayTyping || _arrayAsking(m).any(m.containsKey);
    // maxProperties 0 says what keys an object has (none), as a
    // propertyNames that lists them does; other counts admit every object,
    // and every value of another kind.
    final impliesObject =
        objectTyping ||
        countOf(m['maxProperties']) == 0 ||
        _listsKeys(node, m['propertyNames']);
    final implied =
        (impliesObject ? Kind.object : 0) | (arrayTyping ? Kind.array : 0);
    // Where its keywords are of several kinds, those of `contains`,
    // `propertyNames`, `dependentRequired` and `dependentSchemas`, strings
    // and numbers among them, it is of those kinds.
    final member = _version.isJsonSchema;
    final keyed =
        implied |
        (member && _objectMember.any(m.containsKey) ? Kind.object : 0) |
        (member && m.containsKey('contains') ? Kind.array : 0) |
        (_stringKeywords.any(m.containsKey) ? Kind.string : 0) |
        (_numberKeywords.any(m.containsKey) ? Kind.number : 0);
    if (objectAsking || arrayAsking || keyed != 0) constraint = true;

    final format = m['format'];
    final doubleFormat = format == 'float' || format == 'double';
    var binary = format == 'binary';
    // The bytes as they are: `contentEncoding: binary` (MIME's, in any
    // case), or binary content that no other encoding makes text.
    final contentMediaType = m['contentMediaType'];
    final contentEncoding = m['contentEncoding'];
    if (_version.isJsonSchema &&
        ((contentEncoding is String &&
                contentEncoding.toLowerCase() == 'binary') ||
            (contentMediaType is String &&
                !m.containsKey('contentEncoding') &&
                isBinaryMediaType(contentMediaType)))) {
      binary = true;
    }

    final object = objectAsking ? _objectFacet(node, m) : null;
    final array = arrayAsking ? _arrayFacet(node, m) : null;
    // Values another schema met with it lists pass these too.
    final admits = valueCheck(m, _version);
    var objectKinds = (
      kinds: kinds,
      said: said,
      implied: implied,
      keyed: keyed,
    );
    if (object != null && _noObject(object)) {
      objectKinds = _withoutObjects(kinds, said, implied, keyed);
    }

    var info = _counted(
      Info(
        node: node,
        kinds: objectKinds.kinds,
        said: objectKinds.said,
        typed: typed,
        implied: objectKinds.implied,
        keyed: objectKinds.keyed,
        literals: literals,
        object: object,
        array: array,
        doubleFormat: doubleFormat,
        binary: binary,
        doc: _doc(m),
        readOnly: m['readOnly'] == true,
        writeOnly: m['writeOnly'] == true,
        constraint: constraint || doubleFormat || binary || admits != null,
        admits: admits,
      ),
    );
    if (m.containsKey('not')) info = _not(node, info);
    _warnConditional(node, m);
    return info;
  }

  /// [info] with only the values its `not` leaves (`Refuter.refuted`), where
  /// a Dart type says them: of other kinds, objects without a key, arrays of
  /// other lengths, values of a list. The values `enum` / `const` list are
  /// left out of the whole schema (`_notValues`). Any other `not` is
  /// ignored, with a warning.
  Info _not(Node node, Info info) {
    final notNode = node.child('not');
    final left = refuter.refuted(notNode, [node]);
    if (left != null) {
      final restricted = restrict(info, left);
      if (restricted != null) return restricted.copyWith(constraint: true);
    }
    if (_notValuesOf(node) != null) return info;
    _notIgnored(node);
    _warnNot(notNode);
    return info;
  }

  /// [whole] admitting no value: what it says of itself, with no kind.
  static Info _never(Info whole) => Info(
    node: whole.node,
    kinds: 0,
    said: true,
    doc: whole.doc,
    readOnly: whole.readOnly,
    writeOnly: whole.writeOnly,
    constraint: true,
  );

  /// [whole] with the values of [variants] alone, the parts of it left
  /// ([_never] where none is): the one left with what [whole] says of
  /// itself, or their union at [node].
  Info _partsLeft(
    Node node,
    Info whole,
    List<Variant> variants,
    bool exactlyOne,
    Discriminator? discriminator, {
    bool passes = false,
  }) {
    if (variants.isEmpty) return _never(whole);
    if (variants.length == 1) {
      final single = variants.single.info;
      return single.copyWith(
        doc: whole.doc.orElse(single.doc),
        readOnly: whole.readOnly || single.readOnly,
        writeOnly: whole.writeOnly || single.writeOnly,
      );
    }
    return _unionInfo(
      node,
      variants,
      exactlyOne,
      discriminator,
      doc: whole.doc,
      readOnly: whole.readOnly,
      writeOnly: whole.writeOnly,
      passes: passes,
    );
  }

  /// [info] with only the values [set] has; `null` where no Dart type says
  /// that: the numbers but the integers, values listed beside every value
  /// of another kind but `null` (the one value of its kind, which is listed
  /// with them), objects by keys in a union of them.
  Info? restrict(Info info, ValueSet set) {
    if (set.isAll) return info;
    if (set.isEmpty || info.isNever) return _never(info);
    final union = info.union;
    if (union != null) {
      final kept = <Variant>[];
      var same = true;
      for (final v in union.variants) {
        final r = restrict(v.info, set);
        if (r == null) return null;
        if (!identical(r, v.info)) same = false;
        if (!r.isNever) kept.add(Variant(v.member, r, keys: v.keys));
      }
      if (same) return info;
      return _partsLeft(
        info.node,
        info,
        kept,
        union.exactlyOne,
        union.discriminator,
        passes: union.passes,
      );
    }
    final literals = info.literals;
    if (literals != null) {
      final kept = [
        for (final v in literals)
          if (set.contains(v)) v,
      ];
      if (kept.length == literals.length) return info;
      var k = 0;
      for (final v in kept) {
        k |= Kind.of(v);
      }
      return info.copyWith(
        kinds: info.effectiveKinds & k,
        said: true,
        literals: kept,
        clearAlias: true,
      );
    }
    final effective = info.effectiveKinds;
    // Where nothing says its kinds, its keywords make it some, and a schema
    // met with it that says others passes those: the kinds it keeps are
    // those a meet passes ([Info.kinds]).
    final scope = info.said ? effective : info.kinds;
    // The values the set lists of a kind it does not have whole: those
    // [info] may admit, of the kinds it keeps, which are all it admits where
    // nothing else is.
    final listed = [
      for (final v in set.values)
        if (_mayAdmit(info, v, kinds: scope)) v,
    ];
    final arrays = set.arrays != null && scope & Kind.array != 0;
    final objects = set.objects != null && scope & Kind.object != 0;
    var kinds = scope & set.kinds;
    if (listed.isNotEmpty) {
      if (kinds & ~Kind.nul != 0 || arrays || objects) return null;
      final values = [...listed, if (kinds != 0) null];
      var k = 0;
      for (final v in values) {
        k |= Kind.of(v);
      }
      return info.copyWith(
        kinds: scope & k,
        said: true,
        literals: values,
        clearAlias: true,
      );
    }
    // Dart has no type for the numbers but the integers.
    if (scope & Kind.number == Kind.number &&
        kinds & Kind.number == Kind.fraction) {
      return null;
    }
    var array = info.array;
    if (arrays) {
      final lengths = set.arrays!;
      final a = array ?? ArrayFacet();
      final max = a.maxItems;
      final most = lengths.max;
      array = ArrayFacet(
        items: a.items,
        prefix: a.prefix,
        closed: a.closed,
        evaluatesRest: a.evaluatesRest,
        unevaluated: a.unevaluated,
        holders: a.holders,
        branchHolders: a.branchHolders,
        unsaid: a.unsaid,
        said: a.said,
        anyOf: a.anyOf,
        minItems: lengths.min > (a.minItems ?? 0) ? lengths.min : a.minItems,
        maxItems: max == null
            ? most
            : (most == null || max < most ? max : most),
        contains: a.contains,
        within: a.within,
        matchless: a.matchless,
      );
      kinds |= Kind.array;
    }
    var object = info.object;
    if (objects) {
      final keys = set.objects!;
      final keyed = _restrictValues(
        (object ?? ObjectFacet()).keyed(
          required: keys.present,
          forbidden: keys.absent,
        ),
        keys.values,
        info.node,
      );
      if (keyed == null) return null;
      object = keyed;
      // An object can have no key it both requires and lacks.
      if (!object.required.any(object.forbidden.contains) &&
          !_noObject(object)) {
        kinds |= Kind.object;
      }
    }
    if (kinds == scope && !arrays && !objects) return info;
    return info.copyWith(
      kinds: kinds,
      said: info.said,
      array: array,
      object: object,
      constraint: true,
      clearAlias: true,
    );
  }

  /// [object] with the value at each key of [values] among those of its
  /// set, as said at [at], where it has the key; `null` where no Dart type
  /// says that ([restrict]). A key whose value is then none is one no
  /// object has.
  ObjectFacet? _restrictValues(
    ObjectFacet object,
    Map<String, ValueSet> values,
    Node at,
  ) {
    if (values.isEmpty) return object;
    final properties = {...object.properties};
    final forbidden = <String>{};
    for (final MapEntry(:key, :value) in values.entries) {
      final allowed = object.allowed;
      if (object.forbidden.contains(key) ||
          (object.closed && allowed != null && !allowed.contains(key))) {
        continue;
      }
      final PropertyFacet facet;
      if (properties[key] case final declared?) {
        facet = declared;
      } else {
        final others = othersAt(object, key);
        if (others == null) return null;
        // Closed beyond its patterns, it has no key none of them matches.
        if (object.closedBeyondPatterns && others.isEmpty) continue;
        facet = PropertyFacet(others);
      }
      // A key nothing says the value of has any value; one whose value
      // cannot be read yet ([_readNow]) is not said.
      final before = facet.schemas.isEmpty && facet.plain
          ? Info(node: at)
          : _readNow(() => propertyInfo(facet));
      if (before == null) return null;
      final left = restrict(before, value);
      if (left == null) return null;
      properties[key] = facet.restricted(value, at);
      if (left.isNever) forbidden.add(key);
    }
    return ObjectFacet(
      properties: properties,
      required: object.required,
      additional: object.additional,
      unevaluated: object.unevaluated,
      closed: object.closed,
      allowed: object.allowed,
      patterns: object.patterns,
      closedBeyondPatterns: object.closedBeyondPatterns,
      hasPropertiesKeyword: object.hasPropertiesKeyword,
      forbidden: {...object.forbidden, ...forbidden},
      minProperties: object.minProperties,
      minPropertiesAt: object.minPropertiesAt,
      maxProperties: object.maxProperties,
      maxPropertiesAt: object.maxPropertiesAt,
      names: object.names,
    );
  }

  /// The values a `not` that lists values (`enum`, `const`) leaves out,
  /// each with where it is: those it lists that its other keywords admit,
  /// where they decide each (`Refuter.accepts`; `not: { const: a, type:
  /// string }`). `not: { not: { not: X } }` is `not: X`. `null` for any
  /// other `not` (kanagata's `excluded`).
  List<(Object?, Node)>? _notValuesOf(Node node) {
    var notNode = node.child('not');
    var n = notNode.value;
    for (
      var x = refuter.notOnly(refuter.notOnly(n));
      x != null;
      x = refuter.notOnly(refuter.notOnly(n))
    ) {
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
      final accepted = refuter.accepts(n, x);
      if (accepted == null) return null;
      if (accepted) out.add((x, at));
    }
    return out;
  }

  /// [info], the schema at [node], without the values its `not` lists
  /// ([rejected], each with where it is): left out of the values it lists,
  /// of each member of a union. Where there is no list, Dart leaves out
  /// null, the booleans (`boolean` without `true` is `false`) and the empty
  /// string where its `maxLength: 0` leaves no other alone, or that of the
  /// schema it is read [within]; the other
  /// values its kinds admit stay: with a warning on each where one is left
  /// out, else on the whole `not`. One no kind admits asks nothing.
  Info _notValues(
    Node node,
    Info info,
    List<(Object?, Node)> rejected, {
    Node? within,
  }) {
    final staying = <int>{};
    final removed = <int>{};
    final values = [for (final (v, _) in rejected) v];
    bool emptyOnly(Node n) {
      final m = n.map ?? const <String, Object?>{};
      return countOf(m['maxLength']) == 0 && admitting(m, _version)('');
    }

    final result = _leaveOut(
      info,
      values,
      staying,
      removed,
      emptyOnly: emptyOnly(node) || (within != null && emptyOnly(within)),
    );
    if (staying.isEmpty) return result;
    _notIgnored(node);
    if (removed.isNotEmpty) {
      for (final i in staying.toList()..sort()) {
        _diagnostics.warn(rejected[i].$2.at, _notIgnoredForValue);
      }
      return result;
    }
    _warnNot(node.child('not'));
    return result;
  }

  /// Whether [info] may admit [value]: not one no Dart value holds
  /// ([inexact]), nor where its kinds or values leave it out, nor where it
  /// is an object without a key [info] requires, with one it forbids, or
  /// with a value its property does not admit; nor an array of a length it
  /// does not admit, or with an item its position does not. A property or
  /// item whose schemas cannot be read yet ([_readNow]) may admit any value.
  /// Its kinds are [kinds] where given (those a meet passes, of what says
  /// none: [restrict]).
  bool _mayAdmit(Info info, Object? value, {int? kinds}) {
    if (inexact(value)) return false;
    final union = info.union;
    if (union != null) {
      return union.variants.any((v) => _mayAdmit(v.info, value));
    }
    if (Kind.of(value) & (kinds ?? info.effectiveKinds) == 0) return false;
    final literals = info.literals;
    if (literals != null) return literals.any((l) => jsonEquals(l, value));
    if (info.admits case final check? when !check(value)) return false;
    return _shapeAdmits(info, value);
  }

  /// Whether [value], an object or an array, is one the object and array
  /// facets of [info] may admit (see [_mayAdmit]): with the keys it
  /// requires, none it forbids or closes the object to, as many as its
  /// counts admit, and values its properties, patterns and
  /// `additionalProperties` may admit; with as many items as it admits, each
  /// one its position may admit. A value of another kind is.
  bool _shapeAdmits(Info info, Object? value) {
    final object = info.object;
    if (value is Map<String, Object?> && object != null) {
      if (!object.required.every(value.containsKey)) return false;
      if (object.forbidden.any(value.containsKey)) return false;
      if (value.length < (object.minProperties ?? 0)) return false;
      if (object.maxProperties case final max? when value.length > max) {
        return false;
      }
      final allowed = object.allowed;
      for (final entry in value.entries) {
        final p = object.properties[entry.key];
        final Info? at;
        if (p != null) {
          at = _readNow(() => propertyInfo(p));
        } else {
          if (object.closed &&
              allowed != null &&
              !allowed.contains(entry.key)) {
            return false;
          }
          final others = othersAt(object, entry.key);
          // A pattern Dart cannot read may match it.
          if (others == null) continue;
          if (others.isEmpty) {
            if (object.closedBeyondPatterns) return false;
            continue;
          }
          at = _readNow(() => meetNodes(others.first, others));
        }
        if (at != null && !_mayAdmit(at, entry.value)) return false;
      }
    }
    final array = info.array;
    if (value is List<Object?> && array != null) {
      // No array a facet that admits none has is here: such a facet leaves
      // the arrays out of [Info.effectiveKinds].
      if (value.length < (array.minItems ?? 0)) return false;
      if (array.maxItems case final max? when value.length > max) return false;
      for (var i = 0; i < value.length; i++) {
        final List<Node> schemas;
        if (i < array.prefix.length) {
          schemas = array.prefix[i];
        } else if (array.closed) {
          return false;
        } else {
          schemas = array.items;
        }
        if (schemas.isEmpty) continue;
        final at = _readNow(() => meetNodes(schemas.first, schemas));
        if (at != null && !_mayAdmit(at, value[i])) return false;
      }
    }
    return true;
  }

  /// The value of a property or item [read] reads, of the schema being read
  /// (in [restrict], [_mayAdmit], [_adds], [_keysAdmitNone] or [_valueAt]):
  /// `null` where it cannot be read yet, as it reaches that schema (`next`
  /// of `Node: { properties: { next: { $ref: Node } } }`), or meets an
  /// error, which is reported where it is read again.
  Info? _readNow(Info Function() read) {
    try {
      return read();
    } on GenerateError {
      return null;
    }
  }

  /// [info] without the values [rejected] (see [_notValues]); the positions
  /// of those it cannot leave out are added to [staying], and of those it
  /// leaves out to [removed]. Where the strings it admits are the empty
  /// string alone ([emptyOnly]), leaving it out leaves out the strings.
  Info _leaveOut(
    Info info,
    List<Object?> rejected,
    Set<int> staying,
    Set<int> removed, {
    bool emptyOnly = false,
  }) {
    final literals = info.literals;
    if (literals != null) {
      final kept = <Object?>[];
      for (final v in literals) {
        final i = rejected.indexWhere((r) => jsonEquals(r, v));
        if (i < 0) {
          kept.add(v);
        } else {
          removed.add(i);
        }
      }
      if (kept.length == literals.length) return info;
      // The kinds of the values left; another list of values is not the
      // schema a reference names.
      var k = 0;
      for (final v in kept) {
        k |= Kind.of(v);
      }
      return info.copyWith(
        kinds: info.effectiveKinds & k,
        said: true,
        literals: kept,
        clearAlias: true,
      );
    }
    final union = info.union;
    if (union != null) {
      final variants = [
        for (final v in union.variants)
          Variant(
            v.member,
            _leaveOut(v.info, rejected, staying, removed, emptyOnly: emptyOnly),
            keys: v.keys,
          ),
      ];
      var same = true;
      for (var i = 0; i < variants.length; i++) {
        same = same && identical(variants[i].info, union.variants[i].info);
      }
      if (same) return info;
      return _unionInfo(
        info.node,
        variants,
        union.exactlyOne,
        union.discriminator,
        doc: info.doc,
        readOnly: info.readOnly,
        writeOnly: info.writeOnly,
        passes: union.passes,
      );
    }
    final kinds = info.effectiveKinds;
    var left = kinds;
    final booleans = <bool>{};
    for (var i = 0; i < rejected.length; i++) {
      final r = rejected[i];
      if (r == null && kinds & Kind.nul != 0) {
        left &= ~Kind.nul;
        removed.add(i);
      } else if (r == '' && emptyOnly && kinds & Kind.string != 0) {
        left &= ~Kind.string;
        removed.add(i);
      } else if (r is bool && kinds & Kind.boolean != 0) {
        booleans.add(r);
        removed.add(i);
      } else if (r != null && _mayAdmit(info, r)) {
        staying.add(i);
      }
    }
    // The boolean it does not list, of boolean.
    final other = booleans.length == 1 ? !booleans.single : null;
    if (booleans.isNotEmpty) left &= ~Kind.boolean;
    if (left == kinds) return info;
    // A reference without null is the reference; one with other kinds left
    // out is not the schema it names.
    final rest = info.copyWith(
      kinds: left,
      said: true,
      constraint: true,
      clearAlias: booleans.isNotEmpty,
    );
    if (other == null) return rest;
    if (left & ~Kind.nul == 0) {
      return info.copyWith(
        kinds: Kind.boolean | left,
        said: true,
        literals: [other, if (left != 0) null],
        constraint: true,
        clearAlias: true,
      );
    }
    return _unionInfo(
      info.node,
      [
        Variant(info.node, rest),
        Variant(
          info.node,
          Info(
            node: info.node,
            kinds: Kind.boolean,
            said: true,
            literals: [other],
            constraint: true,
          ),
        ),
      ],
      true,
      null,
      doc: info.doc,
      readOnly: info.readOnly,
      writeOnly: info.writeOnly,
    );
  }

  void _warnNot(Node notNode) =>
      _diagnostics.warn(notNode.at, _notIgnoredMessage);

  static const _notIgnoredMessage =
      'not is ignored: Dart has no type for what it leaves out';

  static const _notIgnoredForValue =
      'not is ignored for this value: Dart has no type that leaves it out';

  static bool _isEmpty(Map<String, Object?> m) => m.keys.every(_isAnnotation);

  /// Whether [schema], an `unevaluatedProperties` or `unevaluatedItems`,
  /// asks something of what is left to it: `false`, or a schema that does
  /// not admit every value.
  static bool _asksOfRest(Object? schema) =>
      schema == false || (schema is Map<String, Object?> && !_isEmpty(schema));

  Doc _doc(Map<String, Object?> m) {
    final title = m['title'];
    final description = m['description'];
    return Doc(
      title: title is String ? title : null,
      description: description is String ? description : null,
      deprecated: m['deprecated'] == true,
      hasDefault: m.containsKey('default'),
      defaultValue: m['default'],
      constraints: _constraints(m),
    );
  }

  /// The value constraints [m] states as JSON Schema defines them
  /// ([Doc.constraints]), of numbers a Dart number holds: in 3.0, `minimum`
  /// beside `exclusiveMinimum: true` is `exclusiveMinimum` (and `maximum`
  /// beside `exclusiveMaximum: true` `exclusiveMaximum`).
  Map<String, Object?> _constraints(Map<String, Object?> m) {
    bool isNumber(Object? n) => n is int || (n is double && n.isFinite);
    final constraints = <String, Object?>{};
    for (final (inclusive, exclusive) in const [
      ('minimum', 'exclusiveMinimum'),
      ('maximum', 'exclusiveMaximum'),
    ]) {
      final bound = m[inclusive];
      final open = m[exclusive];
      if (!_version.isJsonSchema) {
        if (isNumber(bound)) {
          constraints[open == true ? exclusive : inclusive] = bound;
        }
        continue;
      }
      if (isNumber(bound)) constraints[inclusive] = bound;
      if (isNumber(open)) constraints[exclusive] = open;
    }
    final step = m['multipleOf'];
    if (isNumber(step) && (step as num) > 0) constraints['multipleOf'] = [step];
    for (final key in const [
      'minLength',
      'maxLength',
      'pattern',
      'minItems',
      'maxItems',
      'uniqueItems',
      'minProperties',
      'maxProperties',
    ]) {
      final value = m[key];
      if (switch (key) {
        'pattern' => value is String,
        'uniqueItems' => value == true,
        _ => countOf(value) != null,
      }) {
        constraints[key] = key == 'pattern' ? [value] : value;
      }
    }
    return constraints.isEmpty ? const {} : constraints;
  }

  ObjectFacet _objectFacet(Node node, Map<String, Object?> m) {
    final properties = <String, PropertyFacet>{};
    final props = m['properties'];
    if (props is Map<String, Object?>) {
      final propsNode = node.child('properties');
      for (final name in props.keys) {
        properties[name] = PropertyFacet([propsNode.child(name)]);
      }
    }
    final required = <String>{};
    final req = m['required'];
    if (req is List<Object?>) {
      for (final r in req) {
        if (r is String) required.add(r);
      }
    }
    final patterns = <(String, Node)>[];
    // The keys a pattern of fixed text names ([fixedTexts]) that no
    // property declares, in the order of the patterns.
    final named = <String>[];
    final pp = m['patternProperties'];
    if (_version.isJsonSchema && pp is Map<String, Object?>) {
      final ppNode = node.child('patternProperties');
      for (final key in pp.keys) {
        patterns.add((key, ppNode.child(key)));
        for (final text in fixedTexts(key) ?? const <String>[]) {
          if (!properties.containsKey(text) && !named.contains(text)) {
            named.add(text);
          }
        }
      }
    }
    // A property a pattern matches has its value too; one whose pattern
    // Dart cannot read gives it none.
    if (patterns.isNotEmpty) {
      for (final MapEntry(key: name, value: property) in properties.entries) {
        final matches = [
          for (final (pattern, _) in patterns) _matchesPattern(pattern, name),
        ];
        if (matches.contains(null)) continue;
        for (final (i, (_, s)) in patterns.indexed) {
          if (matches[i]!) property.schemas.add(s);
        }
      }
    }
    // A key a pattern names is a property, of the patterns that match it,
    // and the pattern keys no other.
    for (final key in named) {
      properties[key] = PropertyFacet([
        for (final (pattern, s) in patterns)
          if (_matchesPattern(pattern, key) == true) s,
      ]);
    }
    patterns.removeWhere((p) => fixedTexts(p.$1) != null);
    List<Node>? additional;
    var closed = false;
    // unevaluatedProperties is additionalProperties where nothing next to
    // it evaluates (`_unevaluated`).
    final apKey = m.containsKey('additionalProperties')
        ? 'additionalProperties'
        : _unevaluated(m, 'unevaluatedProperties') != null
        ? 'unevaluatedProperties'
        : null;
    // A value that is no schema admits every value, as `true` does.
    final ap = apKey == null ? null : m[apKey];
    if (ap == false) {
      if (patterns.isEmpty) closed = true;
    } else if (ap is Map<String, Object?> && !_isEmpty(ap)) {
      additional = [node.child(apKey!)];
    } else if (apKey != null) {
      additional = const [];
    }
    List<Node>? unevaluated;
    if (_version.isJsonSchema &&
        apKey == null &&
        m.containsKey('unevaluatedProperties')) {
      // Next to the applicators that evaluate for it, it types the keys
      // none of them evaluates, once they are met (`ObjectFacet.evaluatedBy`).
      final unread = _asksOfRest(m['unevaluatedProperties'])
          ? _evaluatesUnread(
              node,
              const {},
              {},
              top: true,
              perPart: _perPart.contains(cacheKey(node)),
            )
          : null;
      if (unread != null) {
        // As if it were not there.
        _diagnostics.warn(
          childAt(node, 'unevaluatedProperties'),
          'unevaluatedProperties is ignored: which keys are left to it '
          'depends on $unread',
        );
      }
      // One that admits every value keeps the keys left in a map.
      unevaluated = unread == null
          ? [node.child('unevaluatedProperties')]
          : null;
    }
    final min = countOf(m['minProperties']);
    final max = countOf(m['maxProperties']);
    return _keyless(
      ObjectFacet(
        properties: properties,
        required: required,
        additional: additional,
        unevaluated: unevaluated,
        closed: closed,
        allowed: closed ? properties.keys.toSet() : null,
        patterns: patterns,
        closedBeyondPatterns: ap == false && patterns.isNotEmpty,
        hasPropertiesKeyword: props is Map<String, Object?>,
        minProperties: min,
        minPropertiesAt: min == null ? null : node.child('minProperties'),
        maxProperties: max,
        maxPropertiesAt: max == null ? null : node.child('maxProperties'),
        names: _asksOfNames(m['propertyNames'])
            ? [node.child('propertyNames')]
            : const [],
      ),
    );
  }

  /// Whether the `propertyNames` [names] of the schema at [node] says the
  /// keys: the strings its values are, none where it admits no string, or
  /// those of its `pattern` (kanagata's `readsKeys`, whose templates key the
  /// object by them).
  bool _listsKeys(Node node, Object? names) {
    if (!_asksOfNames(names)) return false;
    if (names == false) return true;
    if (names is Map<String, Object?> && names['pattern'] is String) {
      return true;
    }
    final namesNode = node.child('propertyNames');
    final left = refuter.refuted(namesNode, const []);
    if (left != null && left.kinds & Kind.string != 0) return true;
    return refuter.listed(namesNode) != null;
  }

  /// Whether a `propertyNames` asks anything of keys: every key is a string
  /// already.
  bool _asksOfNames(Object? names) {
    if (!_version.isJsonSchema || names == null || names == true) return false;
    if (names is! Map<String, Object?>) return names == false;
    return names.keys.any(
      (k) => !_isAnnotation(k) && !(k == 'type' && names['type'] == 'string'),
    );
  }

  /// The keywords that make a value without `type` an object, as `type`
  /// would.
  List<String> _objectTyping(Map<String, Object?> m) =>
      _version.isJsonSchema ? _objectTyping31 : _objectTyping30;

  /// The keywords of objects the object facet reads that do not make a
  /// value one.
  List<String> _objectAsking(Map<String, Object?> m) =>
      _version.isJsonSchema ? _objectAsking31 : _objectAsking30;

  /// The keywords that make a value without `type` an array, as `type`
  /// would.
  List<String> _arrayTyping(Map<String, Object?> m) =>
      _version.isJsonSchema ? _arrayTyping31 : _arrayTyping30;

  /// The keywords of arrays the array facet reads that do not make a value
  /// one.
  List<String> _arrayAsking(Map<String, Object?> m) =>
      _version.isJsonSchema ? _arrayAsking31 : _arrayAsking30;

  /// `unevaluatedProperties` / `unevaluatedItems` where nothing next to it
  /// evaluates: then it is `additionalProperties` / `items`. `null` where
  /// it is not that, or absent.
  Object? _unevaluated(Map<String, Object?> m, String key) {
    if (!_version.isJsonSchema || !m.containsKey(key)) return null;
    final evaluating = key == 'unevaluatedItems'
        ? _evaluatingItems
        : _evaluating;
    return evaluating.any(m.containsKey) ? null : m[key];
  }

  /// Of an `unevaluatedProperties` in the schema at [node]: the keywords the
  /// analysis does not read (an `if` / `then` / `else` no Dart type says,
  /// `dependentSchemas`) that evaluate keys not evaluated anyway: by the
  /// schemas on the way to them ([named], [patterns]) and those that apply
  /// wherever they do ([_keysAnyway]); in it or in a schema its `allOf`,
  /// `oneOf`, `anyOf`, references and the part of an `if` / `then` /
  /// `else` every object matches ([_conditionalParts]) reach (not past one
  /// that evaluates every key); `null` where none does (kanagata's
  /// `ifAdds`). Which keys are left to it depends on the value where one
  /// does: no Dart type says that. Read [perPart], an `if` / `then` /
  /// `else` that asks something, in it or in the schemas its `allOf` lists
  /// at any depth, evaluates in each of its parts ([_partsRead]), as allOf
  /// does.
  String? _evaluatesUnread(
    Node node,
    Set<String> named,
    Set<String> visiting, {
    required bool top,
    List<String> patterns = const [],
    bool perPart = false,
  }) {
    final here = document.enter(node);
    if (!visiting.add(here.key)) return null;
    final m = here.map;
    if (m == null) return null;
    final anyway = _keysAnyway(here, {}, top: top);
    if (anyway == null) return null;
    final names = {...named, ...anyway.names};
    final matched = [...patterns, ...anyway.patterns];
    bool evaluatesOthers(Node branch) {
      final keys = _evaluatedKeys(branch, {});
      return keys == null ||
          keys.any(
            (k) =>
                !names.contains(k) &&
                !matched.any((p) => _matchesPattern(p, k) == true),
          );
    }

    // An if / then / else a Dart type says evaluates in the part every
    // object matches, as allOf does.
    final objectParts = _conditionalParts(here, m, Kind.object);
    final apart =
        perPart && _asksConditional(m) && _conditionalOf(here, m) == null;
    if (!apart &&
        m.containsKey('if') &&
        _conditionalOf(here, m) == null &&
        [
          'if',
          if (m.containsKey('then')) 'then',
          if (m.containsKey('else')) 'else',
        ].any((k) => evaluatesOthers(here.child(k)))) {
      return 'if / then / else';
    }
    final dependent = m['dependentSchemas'];
    if (dependent is Map<String, Object?> &&
        dependent.keys.any(
          (k) => evaluatesOthers(here.child('dependentSchemas').child(k)),
        )) {
      return 'dependentSchemas';
    }
    final reached = <(Node, bool)>[
      if (m[r'$ref'] case final String ref)
        (document.resolve(here, ref), false),
      if (m[r'$dynamicRef'] case final String ref)
        (_dynamicReach(here, ref).node, false),
      for (final key in const ['allOf', 'oneOf', 'anyOf'])
        if (m[key] case final List<Object?> members)
          for (var i = 0; i < members.length; i++)
            (here.child(key).child('$i'), perPart && key == 'allOf'),
      for (final part in objectParts) (part, false),
      if (apart)
        for (final key in const ['if', 'then', 'else'])
          if (m.containsKey(key)) (here.child(key), false),
    ];
    for (final (r, inParts) in reached) {
      final unread = _evaluatesUnread(
        r,
        names,
        visiting,
        top: false,
        patterns: matched,
        perPart: inParts,
      );
      if (unread != null) return unread;
    }
    return null;
  }

  /// The keys the schema at [node] evaluates wherever it matches: those its
  /// `properties` name and its `patternProperties` match, and so of the
  /// schemas its references, `allOf` and the part of an `if` / `then` /
  /// `else` every object matches reach; `null` where it evaluates every key
  /// (`additionalProperties`, and an `unevaluatedProperties` but the one
  /// they are read for, at [top]).
  ({Set<String> names, List<String> patterns})? _keysAnyway(
    Node node,
    Set<String> visiting, {
    required bool top,
  }) {
    final here = document.enter(node);
    final names = <String>{};
    final patterns = <String>[];
    if (!visiting.add(here.key)) return (names: names, patterns: patterns);
    final m = here.map;
    if (m == null) return (names: names, patterns: patterns);
    if (m.containsKey('additionalProperties') ||
        (!top && m.containsKey('unevaluatedProperties'))) {
      return null;
    }
    if (m['properties'] case final Map<String, Object?> props) {
      names.addAll(props.keys);
    }
    if (m['patternProperties'] case final Map<String, Object?> pp) {
      patterns.addAll(pp.keys);
    }
    final held = <Node>[
      if (m[r'$ref'] case final String ref) document.resolve(here, ref),
      if (m['allOf'] case final List<Object?> members)
        for (var i = 0; i < members.length; i++)
          here.child('allOf').child('$i'),
      ..._conditionalParts(here, m, Kind.object),
    ];
    for (final h in held) {
      final more = _keysAnyway(h, visiting, top: false);
      if (more == null) return null;
      names.addAll(more.names);
      patterns.addAll(more.patterns);
    }
    return (names: names, patterns: patterns);
  }

  /// The keys the schema at [node] may evaluate: those its `properties`
  /// name, and those of the schemas its applicators hold for the value
  /// itself; `null` where it may evaluate others (`additionalProperties`,
  /// `patternProperties`, `unevaluatedProperties`, a `$dynamicRef`).
  Set<String>? _evaluatedKeys(Node node, Set<String> visiting) {
    final here = document.enter(node);
    if (!visiting.add(here.key)) return const {};
    final m = here.map;
    if (m == null) return const {};
    if (m.containsKey('additionalProperties') ||
        m.containsKey('patternProperties') ||
        m.containsKey('unevaluatedProperties') ||
        m.containsKey(r'$dynamicRef')) {
      return null;
    }
    final keys = <String>{};
    if (m['properties'] case final Map<String, Object?> props) {
      keys.addAll(props.keys);
    }
    final held = <Node>[
      if (m[r'$ref'] case final String ref) document.resolve(here, ref),
      for (final key in const ['allOf', 'oneOf', 'anyOf'])
        if (m[key] case final List<Object?> members)
          for (var i = 0; i < members.length; i++) here.child(key).child('$i'),
      if (m.containsKey('if'))
        for (final key in const ['if', 'then', 'else'])
          if (m.containsKey(key)) here.child(key),
      if (m['dependentSchemas'] case final Map<String, Object?> dependent)
        for (final name in dependent.keys)
          here.child('dependentSchemas').child(name),
    ];
    for (final h in held) {
      final more = _evaluatedKeys(h, visiting);
      if (more == null) return null;
      keys.addAll(more);
    }
    return keys;
  }

  ArrayFacet _arrayFacet(Node node, Map<String, Object?> m) {
    final prefix = <List<Node>>[];
    var items = <Node>[];
    var closed = false;
    // unevaluatedItems is items where nothing else evaluates the rest.
    final itemsKey = m.containsKey('items') ? 'items' : 'unevaluatedItems';
    final it = itemsKey == 'items'
        ? m['items']
        : _unevaluated(m, 'unevaluatedItems');
    if (_version.isJsonSchema) {
      final pi = m['prefixItems'];
      if (pi is List<Object?>) {
        final piNode = node.child('prefixItems');
        for (var i = 0; i < pi.length; i++) {
          prefix.add([piNode.child('$i')]);
        }
      }
      if (it == false) {
        closed = true;
      } else if (it is Map<String, Object?>) {
        items = [node.child(itemsKey)];
      }
    } else if (it is Map<String, Object?>) {
      items = [node.child('items')];
    }
    // Items that admit no value admit no item past the prefix, as
    // `items: false` (one being read already may admit any).
    if (items.isNotEmpty &&
        (_readNow(() => analyze(items.single))?.isNever ?? false)) {
      items = [];
      closed = true;
    }
    final minItems = countOf(m['minItems']);
    var maxItems = countOf(m['maxItems']);
    // uniqueItems: past the prefix, no more items than the values items
    // lists.
    if (m['uniqueItems'] == true && !closed && it is Map<String, Object?>) {
      final values = refuter.listed(node.child(itemsKey));
      if (values != null) {
        final distinct = <Object?>[];
        for (final v in values) {
          if (!distinct.any((w) => jsonEquals(v, w))) distinct.add(v);
        }
        final most = prefix.length + distinct.length;
        if (maxItems == null || most < maxItems) maxItems = most;
      }
    }
    // Next to the keywords that evaluate for it (applicators, contains),
    // unevaluatedItems types the items none of them evaluates, once they
    // are met (`_evaluated`).
    List<Node>? unevaluated;
    var said = const <String>{};
    if (_version.isJsonSchema &&
        !m.containsKey('items') &&
        m.containsKey('unevaluatedItems') &&
        _evaluatingItems.any(m.containsKey)) {
      final up = m['unevaluatedItems'];
      final says = up == false || (up is Map<String, Object?> && !_isEmpty(up));
      final unread = says
          ? _evaluatesUnreadItems(
              node,
              {},
              top: true,
              perPart: _perPart.contains(cacheKey(node)),
            )
          : null;
      if (unread != null) {
        // Read as `true`: it admits every item, and evaluates every item.
        _diagnostics.warn(
          childAt(node, 'unevaluatedItems'),
          'unevaluatedItems is ignored: which items are left to it depends '
          'on $unread',
        );
      }
      // The cases of what evaluates the items are read, past those of
      // `contains` (kanagata's `itemCases`), where they are not too many.
      final ev = says && unread == null
          ? _itemsEvaluated(node, top: true)
          : null;
      final many = ev != null && !ev.rest && _manyItemCases(ev);
      if (many) {
        _diagnostics.info(
          childAt(node, 'unevaluatedItems'),
          'unevaluatedItems is ignored: which items are left to it makes '
          'more than 1000 cases',
        );
      }
      final read = says && unread == null && !many;
      unevaluated = read ? [node.child('unevaluatedItems')] : const [];
      if (read) said = _unowedCounts(node);
    }
    final own = ArrayFacet(
      items: items,
      prefix: prefix,
      closed: closed,
      // `items` that admits every item evaluates it.
      evaluatesRest:
          _version.isJsonSchema && m.containsKey(itemsKey) && it != null,
      unevaluated: unevaluated,
      said: said,
      minItems: minItems,
      maxItems: maxItems,
    );
    if (!_version.isJsonSchema || !m.containsKey('contains')) return own;
    return _contains(node, m, own);
  }

  /// Of an `unevaluatedItems` in the schema at [node]: the keywords the
  /// analysis does not read (an `if` / `then` / `else` no Dart type says)
  /// that evaluate items not evaluated anyway: past the first [length],
  /// which the schemas on the way to them evaluate, and those the schemas
  /// that apply wherever they do evaluate ([_itemsEvaluated]); in it or in
  /// a schema its `allOf`, `oneOf`, `anyOf`, references and the part of an
  /// `if` / `then` / `else` every array matches ([_conditionalParts])
  /// reach (not past one that evaluates every item); `null` where none does
  /// (kanagata's `ifAdds`). Which items are left to it depends on the value
  /// where one does: no Dart type says that. Read [perPart], as
  /// [_evaluatesUnread] reads it.
  String? _evaluatesUnreadItems(
    Node node,
    Set<String> visiting, {
    required bool top,
    int length = 0,
    bool perPart = false,
  }) {
    final here = document.enter(node);
    if (!visiting.add(here.key)) return null;
    final m = here.map;
    if (m == null) return null;
    final anyway = _itemsEvaluated(here, top: top);
    if (anyway.rest) return null;
    final evaluated = anyway.length > length ? anyway.length : length;
    // An if / then / else a Dart type says evaluates in the part every
    // array matches, as allOf does.
    final apart =
        perPart && _asksConditional(m) && _conditionalOf(here, m) == null;
    if (!apart &&
        m.containsKey('if') &&
        _conditionalOf(here, m) == null &&
        [
          'if',
          if (m.containsKey('then')) 'then',
          if (m.containsKey('else')) 'else',
        ].any((k) => _addsItems(here.child(k), evaluated))) {
      return 'if / then / else';
    }
    final reached = <(Node, bool)>[
      if (m[r'$ref'] case final String ref)
        (document.resolve(here, ref), false),
      if (m[r'$dynamicRef'] case final String ref)
        (_dynamicReach(here, ref).node, false),
      for (final key in const ['allOf', 'oneOf', 'anyOf'])
        if (m[key] case final List<Object?> members)
          for (var i = 0; i < members.length; i++)
            (here.child(key).child('$i'), perPart && key == 'allOf'),
      for (final part in _conditionalParts(here, m, Kind.array)) (part, false),
      if (apart)
        for (final key in const ['if', 'then', 'else'])
          if (m.containsKey(key)) (here.child(key), false),
    ];
    for (final (r, inParts) in reached) {
      final unread = _evaluatesUnreadItems(
        r,
        visiting,
        top: false,
        length: evaluated,
        perPart: inParts,
      );
      if (unread != null) return unread;
    }
    return null;
  }

  /// Whether the `contains` of the schema at [here] may evaluate an item:
  /// it is there, and an item may match it (`maxContains` is not 0).
  bool _matchesItems(Node here) {
    final contains = here.member('contains');
    return _version.isJsonSchema &&
        contains != null &&
        contains.value != false &&
        countOf(here.child('maxContains').value) != 0;
  }

  /// Whether the schema at [node] may evaluate items past the first
  /// [length]: by a longer `prefixItems`, `items`, `unevaluatedItems` or
  /// `contains`, in it or in the schemas its applicators hold for the value
  /// itself.
  bool _addsItems(Node node, int length) {
    final here = document.enter(node);
    final prefixItems = here.child('prefixItems').list;
    if ((prefixItems != null && prefixItems.length > length) ||
        here.member('items') != null ||
        here.member('unevaluatedItems') != null ||
        _matchesItems(here) ||
        here.member(r'$dynamicRef') != null) {
      return true;
    }
    final held = <Node>[
      if (here.child(r'$ref').value case final String ref)
        document.resolve(here, ref),
      for (final key in const ['allOf', 'oneOf', 'anyOf'])
        if (here.child(key).list case final members?)
          for (var i = 0; i < members.length; i++) here.child(key).child('$i'),
      if (here.member('if') != null)
        for (final key in const ['if', 'then', 'else']) ?here.member(key),
    ];
    return held.any((h) => _addsItems(h, length));
  }

  /// [own], the array a schema's keywords say, with what its `contains`
  /// asks: from `minContains` (1 where it is not given) to `maxContains`
  /// items that match it. A Dart type says how many where every item
  /// matches; that none does where what `contains` admits is said
  /// (kanagata's `notContained`); with `maxContains: 0`, how long the array
  /// is where its `unevaluatedItems: false` closes it past the prefix and
  /// which prefix items match is told; and which where one item matches it
  /// in a closed tuple, which the lowering reads. An `unevaluatedItems:
  /// false` beside it, with nothing else that evaluates, makes the items
  /// past the prefix those `contains` admits. A warning where it says more.
  ArrayFacet _contains(Node node, Map<String, Object?> m, ArrayFacet own) {
    final containsNode = node.child('contains');
    final min = countOf(m['minContains']) ?? 1;
    final max = countOf(m['maxContains']);
    var minItems = own.minItems;
    var maxItems = own.maxItems;
    var matchless = false;
    final contains = <Node>[];
    final within = <ItemsWithin>[];
    var unsaid = const <Node>[];
    int? atLeast(int? x, int y) => x == null || y > x ? y : x;
    int? atMost(int? x, int? y) => x == null ? y : (y == null || x < y ? x : y);
    if (max != null && min > max) {
      matchless = true;
    } else if (refuter.admitsEvery(containsNode)) {
      // Every item matches: the length is from min to max.
      if (min > 0) minItems = atLeast(minItems, min);
      maxItems = atMost(maxItems, max);
    } else if (max == 0 && _notContained(node, m, own, within)) {
      // None matches: the items are those contains does not admit.
    } else if (max == 0 ? _closedPrefixMarks(node, own, containsNode) : null
        case final closedMarks?) {
      // The array ends before the first prefix item that matches it.
      final (lo, hi) = _containsCount(closedMarks, min, max);
      minItems = atLeast(minItems, lo);
      maxItems = atMost(maxItems, hi);
    } else if (min == 1 && max == null && _closedTuple(own)) {
      contains.add(containsNode);
    } else if (min > 0 || max != null) {
      // No Dart type says it here; an `unevaluatedItems` around it can say
      // it, which the lowering warns where none does.
      unsaid = [containsNode, if (max != null) node.child('maxContains')];
      // Said in a closed tuple the parts it is met with make.
      if (min == 1 && max == null) _once.add(containsNode.key);
    }
    return ArrayFacet(
      items: own.items,
      prefix: own.prefix,
      closed: own.closed,
      evaluatesRest: own.evaluatesRest,
      unevaluated: own.unevaluated,
      // It evaluates the items that match it, where one can.
      holders: _matchesItems(node) ? [node] : const [],
      unsaid: unsaid,
      said: own.said,
      minItems: minItems,
      maxItems: maxItems,
      contains: contains,
      within: within,
      matchless: matchless,
    );
  }

  /// The warning of a `contains` or `maxContains` [keyword] no Dart type
  /// says (see [ArrayFacet.unsaid]).
  void warnUnsaid(Node keyword) {
    if (keyword.pointer.endsWith('/maxContains')) {
      _diagnostics.warn(
        keyword.at,
        'maxContains is ignored: a Dart list does not say how many items '
        'match',
      );
    } else {
      _diagnostics.warn(
        keyword.at,
        'contains is ignored: a Dart list does not say which items match',
      );
    }
  }

  /// Of the schema at [node], whose [own] array its `unevaluatedItems:
  /// false` closes past those its keywords evaluate: whether each prefix
  /// item matches the schema [contains], where nothing evaluates an item
  /// past the prefix and that is told ([_itemMarks]); `null` otherwise.
  List<bool>? _closedPrefixMarks(Node node, ArrayFacet own, Node contains) {
    if (own.unevaluated case [final u] when u.value == false) {
      if (_evaluatesPast(_itemsEvaluated(node, top: true), own.prefix)) {
        return null;
      }
      return _itemMarks(own.prefix, contains);
    }
    return null;
  }

  /// Whether [ev] evaluates an item past [prefix] somewhere: itself or
  /// where a branch matches.
  static bool _evaluatesPast(_ItemsEvaluated ev, List<List<Node>> prefix) =>
      ev.rest ||
      ev.length > prefix.length ||
      ev.contained.isNotEmpty ||
      ev.branches.any((b) => _evaluatesPast(b, prefix));

  /// Whether [array] is a closed tuple: one whose length has a bound.
  static bool _closedTuple(ArrayFacet array) =>
      !array.admitsNone && (array.closed || array.maxItems != null);

  /// Adds to [within] what `maxContains: 0` leaves of the items, where it
  /// is said: of the values `contains` does not admit, or, where `items`
  /// lists the values, of those it rejects past any `prefixItems` (whose
  /// items need not be values `items` lists), none of which can match it.
  /// Whether it is said.
  bool _notContained(
    Node node,
    Map<String, Object?> m,
    ArrayFacet own,
    List<ItemsWithin> within,
  ) {
    final containsNode = node.child('contains');
    final left = refuter.refuted(containsNode, const []);
    if (left != null) {
      within.add(ItemsWithin(0, left, containsNode.at));
      return true;
    }
    if (!m.containsKey('items')) return false;
    final values = refuter.listed(node.child('items'));
    if (values == null) return false;
    final verdicts = [
      for (final v in values) refuter.acceptsAt(containsNode, v),
    ];
    if (verdicts.contains(null)) return false;
    if (own.prefix.isNotEmpty) {
      final marks = _itemMarks(own.prefix, containsNode);
      if (marks == null || marks.contains(true)) return false;
    }
    within.add(
      ItemsWithin(
        own.prefix.length,
        ValueSet(
          values: [
            for (var i = 0; i < values.length; i++)
              if (verdicts[i] == false) values[i],
          ],
        ),
        containsNode.at,
      ),
    );
    return true;
  }

  /// Whether each item of [prefix] (the schemas each meets) matches the
  /// schema [contains], where that is told (kanagata's `prefixMarks`): as
  /// [contains] admits every value or none, as the kinds the item and it
  /// admit meet nowhere, as [contains] says only kinds the item's are
  /// within, or as every value an item's schema lists is or is not
  /// admitted. `null` where some is not told. It reads no schema's type,
  /// which can be the array's own, still being read. [contains] is not
  /// `false`, which matches no item: `maxContains: 0` beside it says
  /// nothing ([_notContained]).
  List<bool>? _itemMarks(List<List<Node>> prefix, Node contains) {
    if (refuter.admitsEvery(contains)) return List.filled(prefix.length, true);
    final s = document.enter(contains).map!;
    final kinds = _kindsAtMost(contains);
    final kindOnly = s.keys.every((k) => k == 'type' || _isAnnotation(k));
    bool? mark(List<Node> schemas) {
      var itemKinds = Kind.all;
      for (final n in schemas) {
        itemKinds &= _kindsAtMost(n);
      }
      if (itemKinds & kinds == 0) return false;
      if (kindOnly && itemKinds & ~kinds == 0) return true;
      for (final n in schemas) {
        final values = refuter.listed(n);
        if (values == null) continue;
        final verdicts = [for (final v in values) refuter.accepts(s, v)];
        if (verdicts.every((v) => v == true)) return true;
        if (verdicts.every((v) => v == false)) return false;
      }
      return null;
    }

    final marks = <bool>[];
    for (final schemas in prefix) {
      final m = mark(schemas);
      if (m == null) return null;
      marks.add(m);
    }
    return marks;
  }

  /// The kinds of value the schema at [node] admits at most, as its `type`,
  /// `const` and `enum` say, with those of the schemas its references and
  /// `allOf` reach, and of its `anyOf` / `oneOf` members together; read
  /// from the document alone. Read for keywords 3.1 and 3.2 alone have
  /// (`if`, `contains`, `unevaluatedItems`), where those beside `$ref`
  /// apply too.
  int _kindsAtMost(Node node) {
    final value = node.value;
    if (value == false) return 0;
    final here = document.enter(node);
    final m = here.map;
    if (m == null) return Kind.all;
    var kinds = Kind.all;
    for (final target in refuter.targets(here)) {
      kinds &= _kindsAtMost(target.node);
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
        kinds &= _kindsAtMost(here.child('allOf').child('$i'));
      }
    }
    for (final key in const ['anyOf', 'oneOf']) {
      if (m[key] case final List<Object?> members) {
        var k = 0;
        for (var i = 0; i < members.length; i++) {
          k |= _kindsAtMost(here.child(key).child('$i'));
        }
        kinds &= k;
      }
    }
    return kinds;
  }

  /// Of the schema at [node], whose `unevaluatedItems` is read: the
  /// `contains` and `maxContains` of its parts that no array its Dart type
  /// admits and it rejects is owed to ([ItemCounts]), by key; none where
  /// the arrays or classes of items to read are too many.
  Set<String> _unowedCounts(Node node) {
    final here = document.enter(node);
    final ids = _ItemIds();
    final top = _itemRule(here, ids, top: true);
    final unevaluated = ids.of(here.child('unevaluatedItems'));
    final classes = _itemClasses(ids.nodes);
    if (classes == null) return const {};
    final owed = ItemCounts(top, unevaluated, classes).owed();
    if (owed == null) return const {};
    return {
      for (final MapEntry(key: key, value: counts) in owed.entries) ...[
        if (!counts.contains) ids.holders[key]!.child('contains').key,
        if (!counts.max) ids.holders[key]!.child('maxContains').key,
      ],
    };
  }

  /// The rule of the schema at [node] for [ItemCounts], its item schemas
  /// and holders of `contains` in [ids]: its own `unevaluatedItems` too
  /// unless it is the schema they are read for ([top]). Read in 3.1 and 3.2
  /// alone, which have `unevaluatedItems`.
  ItemRule _itemRule(Node node, _ItemIds ids, {required bool top}) {
    if (node.value == false) return ItemRule.none;
    final here = document.enter(node);
    final m = here.map;
    if (m == null) return ItemRule.any;
    if (_kindsAtMost(here) & Kind.array == 0) return ItemRule.none;
    ItemRule rule(Node at) => _itemRule(at, ids, top: false);
    final parts = [
      for (final target in refuter.targets(here)) rule(target.node),
    ];
    List<ItemRule> members(String key) => [
      if (m[key] case final List<Object?> list)
        for (var i = 0; i < list.length; i++) rule(here.child(key).child('$i')),
    ];
    ItemHolder? holder;
    if (m.containsKey('contains')) {
      ids.holders[here.key] = here;
      holder = ItemHolder(
        here.key,
        ids.of(here.child('contains')),
        countOf(m['minContains']) ?? 1,
        countOf(m['maxContains']),
      );
    }
    return ItemRule(
      prefix: [
        if (m['prefixItems'] case final List<Object?> pi)
          for (var i = 0; i < pi.length; i++)
            ids.of(here.child('prefixItems').child('$i')),
      ],
      items: m.containsKey('items') ? ids.of(here.child('items')) : null,
      unevaluated: !top && m.containsKey('unevaluatedItems')
          ? ids.of(here.child('unevaluatedItems'))
          : null,
      holder: holder,
      minItems: countOf(m['minItems']),
      maxItems: countOf(m['maxItems']),
      parts: [...parts, ...members('allOf')],
      groups: [
        for (final key in const ['oneOf', 'anyOf'])
          if (m.containsKey(key)) members(key),
      ],
      nots: [if (m.containsKey('not')) rule(here.child('not'))],
      conditional: m.containsKey('if')
          ? (
              rule(here.child('if')),
              m.containsKey('then') ? rule(here.child('then')) : null,
              m.containsKey('else') ? rule(here.child('else')) : null,
            )
          : null,
    );
  }

  /// The classes of items for [ItemCounts]: for each, whether a value of it
  /// matches each of the item schemas [schemas]. The values they list, and
  /// `null` and the booleans, are read one by one, and the others by kind;
  /// a schema that says more of one than its kind (`minLength`) is read as
  /// matching it and as not, schemas alike alike. `null` where those are
  /// too many.
  List<List<bool>>? _itemClasses(List<Node> schemas) {
    final listed = [for (final s in schemas) refuter.listed(s)];
    final kinds = [for (final s in schemas) _kindsAtMost(s)];
    final contents = <Object?>[];
    final alike = <int>[];
    for (final s in schemas) {
      var i = contents.indexWhere((c) => jsonEquals(c, s.value));
      if (i < 0) {
        i = contents.length;
        contents.add(s.value);
      }
      alike.add(i);
    }
    final out = <List<bool>>[];
    var tooMany = false;
    void add(List<bool?> verdicts) {
      final open = {
        for (var j = 0; j < schemas.length; j++)
          if (verdicts[j] == null) alike[j],
      }.toList();
      if (open.length > 6) {
        tooMany = true;
        return;
      }
      for (var bits = 0; bits < 1 << open.length; bits++) {
        final c = [
          for (var j = 0; j < schemas.length; j++)
            verdicts[j] ?? bits & (1 << open.indexOf(alike[j])) != 0,
        ];
        if (!out.any((o) => _sameBools(o, c))) out.add(c);
      }
    }

    final values = <Object?>[null, true, false];
    for (final l in listed) {
      for (final x in l ?? const <Object?>[]) {
        if (!values.any((y) => jsonEquals(x, y))) values.add(x);
      }
    }
    for (final x in values) {
      add([for (final s in schemas) refuter.acceptsAt(s, x)]);
    }
    const others = <(int, Object)>[
      (Kind.integer, 0),
      (Kind.fraction, 0.5),
      (Kind.string, ''),
      (Kind.array, <Object?>[]),
      (Kind.object, <String, Object?>{}),
    ];
    for (final (kind, value) in others) {
      add([
        for (var j = 0; j < schemas.length; j++)
          if (kinds[j] & kind == 0 || listed[j] != null)
            false
          else if (_kindOnly(schemas[j], kind))
            refuter.acceptsAt(schemas[j], value)
          else
            null,
      ]);
    }
    return tooMany ? null : out;
  }

  /// Whether [a] and [b] are the same.
  static bool _sameBools(List<bool> a, List<bool> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Whether the schema at [node] admits every value of [kind] or none:
  /// its keywords on values of that kind are `type`, and those of the
  /// schemas its members, `not`, `if` / `then` / `else` that asks something
  /// and references hold for it. Read in 3.1 and 3.2 alone, for
  /// `unevaluatedItems`.
  bool _kindOnly(Node node, int kind) {
    final here = document.enter(node);
    final m = here.map;
    if (m == null) return true;
    for (final target in refuter.targets(here)) {
      if (!_kindOnly(target.node, kind)) return false;
    }
    for (final MapEntry(key: k, value: x) in m.entries) {
      if (!refuter.says(k) || _kindKeywords.contains(k)) continue;
      if (kind != Kind.object && objectKeywords.contains(k)) continue;
      if (kind != Kind.array && arrayKeywords.contains(k)) continue;
      if (kind != Kind.string && _stringKeywords.contains(k)) continue;
      if (kind & Kind.number == 0 && _numberKeywords.contains(k)) continue;
      final held = switch (k) {
        'allOf' || 'anyOf' || 'oneOf' when x is List<Object?> => [
          for (var i = 0; i < x.length; i++) here.child(k).child('$i'),
        ],
        'not' => [here.child(k)],
        'if' || 'then' || 'else' => [if (_asksConditional(m)) here.child(k)],
        _ => null,
      };
      if (held == null || !held.every((h) => _kindOnly(h, kind))) {
        return false;
      }
    }
    return true;
  }

  /// The keywords that say a schema's kinds, or reach other schemas.
  static const _kindKeywords = {'type', r'$ref', r'$dynamicRef', 'nullable'};

  /// What the schema at [node] evaluates of the items of an array wherever
  /// it matches (kanagata's `evaluates`, for items): its own
  /// `unevaluatedItems` too unless it is the schema they are read for
  /// ([top]).
  _ItemsEvaluated _itemsEvaluated(Node node, {required bool top}) {
    final ev = _ItemsEvaluated();
    final here = document.enter(node);
    final m = here.map;
    if (m == null) return ev;
    for (final target in refuter.targets(here)) {
      ev.add(_itemsEvaluated(target.node, top: false));
    }
    if (m['prefixItems'] case final List<Object?> pi
        when pi.length > ev.length) {
      ev.length = pi.length;
    }
    ev.rest =
        ev.rest ||
        m.containsKey('items') ||
        (!top && m.containsKey('unevaluatedItems'));
    if (_matchesItems(here)) ev.contained.add(here);
    if (m['allOf'] case final List<Object?> members) {
      for (var i = 0; i < members.length; i++) {
        ev.add(_itemsEvaluated(here.child('allOf').child('$i'), top: false));
      }
    }
    // So does the part of an if / then / else every array matches.
    for (final part in _conditionalParts(here, m, Kind.array)) {
      ev.add(_itemsEvaluated(part, top: false));
    }
    for (final key in const ['oneOf', 'anyOf']) {
      if (m[key] case final List<Object?> members) {
        for (var i = 0; i < members.length; i++) {
          ev.branches.add(
            _itemsEvaluated(here.child(key).child('$i'), top: false),
          );
        }
      }
    }
    return ev;
  }

  /// Whether what evaluates the items of a value [ev] is read for makes
  /// more than 1000 cases (kanagata's `itemCases`): where it matches, and
  /// where each set of branches whose `contains` evaluates and one other
  /// branch match.
  static bool _manyItemCases(_ItemsEvaluated ev) {
    final branches = _branchCounting(ev, contained: false);
    final counting = branches.where((c) => c).length;
    if (counting == 0) return false;
    var size = branches.length - counting + 1;
    for (var i = 0; i < counting && size <= 1000; i++) {
      size *= 2;
    }
    return size > 1000;
  }

  /// Each branch of [ev], at any depth, as whether a `contains` evaluates
  /// where it matches: its own, or one of the branches it is in
  /// ([contained]) (kanagata's `evaluatingItems`).
  static List<bool> _branchCounting(
    _ItemsEvaluated ev, {
    required bool contained,
  }) => [
    for (final b in ev.branches) ...[
      contained || b.contained.isNotEmpty,
      ..._branchCounting(b, contained: contained || b.contained.isNotEmpty),
    ],
  ];

  /// The fewest and most items of the arrays whose matching items are from
  /// [min] to [max], where [marks] say which of the first items match and
  /// every item past them does (kanagata's `containsCount`).
  static (int, int?) _containsCount(List<bool> marks, int min, int? max) {
    final length = marks.length;
    int matching(int n) => marks.take(n).where((m) => m).length;
    var lo = 0;
    while (lo < length && matching(lo) < min) {
      lo++;
    }
    final short = min - matching(lo);
    if (short > 0) lo += short;
    if (max == null) return (lo, null);
    var hi = length;
    while (matching(hi) > max) {
      hi--;
    }
    if (hi == length) hi += max - matching(length);
    return (lo, hi);
  }

  /// [info], what the schema [m] admits, without the keys its
  /// `dependentRequired` makes require a key no object has ([_neverHas]):
  /// no object has them either, nor, where one is required, is there an
  /// object (design: キーの依存).
  Info _dependentAbsent(Map<String, Object?> m, Info info) {
    final required = m['dependentRequired'];
    if (!_version.isJsonSchema ||
        required is! Map<String, Object?> ||
        info.union != null ||
        info.object == null) {
      return info;
    }
    var result = info;
    for (var changed = true; changed;) {
      changed = false;
      for (final MapEntry(:key, :value) in required.entries) {
        if (value is! List<Object?> || _neverHas(result, key)) continue;
        if (!value.any((k) => k is String && _neverHas(result, k))) continue;
        result = result.copyWith(
          object: result.object!.forbidding({key}),
          meets: result.meets,
        );
        changed = true;
      }
    }
    final object = result.object!;
    if (identical(result, info) || !_noObject(object)) return result;
    final (:kinds, :said, :implied, :keyed) = _withoutObjects(
      result.kinds,
      result.said,
      result.implied,
      result.keyed,
    );
    return result.copyWith(
      kinds: kinds,
      said: said,
      implied: implied,
      keyed: keyed,
      meets: result.meets,
    );
  }

  /// [info], what the schema [m] at [node] admits, with what its
  /// `dependentRequired` and then its `dependentSchemas` ask of the objects
  /// with each key (design: キーの依存): of each case of which keys are
  /// there, in order and those without a key first, a class of the objects
  /// without the keys it leaves out and with those it has as they ask (the
  /// keys listed, the schema met), in an anyOf; a case that requires a key
  /// it leaves out is none, and one whose objects another's are among by
  /// what the keys ask is left out (the first of those alike kept). A key
  /// every object has asks of every object. A key asks nothing where no
  /// object has it ([_neverHas]), where every object has the keys it lists,
  /// and where its schema admits every object or says only what no Dart
  /// type says ([_asksNothingOf]). A key that makes the cases more than 1000
  /// is not read, nor is any after it, with a note at each. The values of
  /// other kinds pass the keys: with them, a union of the classes and those
  /// values, which says its kinds where [info] does.
  Info _dependentKeys(Node node, Map<String, Object?> m, Info info) {
    if (!_version.isJsonSchema) return info;
    // Each key: its keyword, where it is, the keys it lists (of
    // `dependentRequired`).
    final keys = <(String, String, Node, Set<String>?)>[];
    final required = m['dependentRequired'];
    if (required is Map<String, Object?>) {
      final holder = node.child('dependentRequired');
      for (final MapEntry(:key, :value) in required.entries) {
        if (value is! List<Object?>) continue;
        keys.add((
          'dependentRequired',
          key,
          holder.child(key),
          {
            for (final k in value)
              if (k is String) k,
          },
        ));
      }
    }
    final schemas = m['dependentSchemas'];
    if (schemas is Map<String, Object?>) {
      final holder = node.child('dependentSchemas');
      for (final key in schemas.keys) {
        keys.add(('dependentSchemas', key, holder.child(key), null));
      }
    }
    var base = info;
    // The keys that make two cases: each, where it is, the keys it lists,
    // the objects without it and those with it.
    final asking = <(String, Node, Set<String>?, Info, Info)>[];
    for (final (keyword, key, at, names) in keys) {
      if (_neverHas(base, key)) continue;
      final object = base.union == null ? base.object : null;
      if (names != null
          ? names.every((k) => object?.required.contains(k) ?? false)
          : _asksNothingOf(base, key, at) ||
                (refuter.refuted(at, [node])?.within(Kind.object).isEmpty ??
                    false)) {
        continue;
      }
      // The objects with the key.
      final present = names == null
          ? analyze(at)
          : Info(
              node: at,
              implied: Kind.object,
              object: ObjectFacet(required: names),
              constraint: true,
            );
      // Every object has the key: they are as it says.
      if (object?.required.contains(key) ?? false) {
        base = meet(node, [base, present]);
        continue;
      }
      if (2 << asking.length > 1000) {
        _diagnostics.info(
          at.at,
          '$keyword is ignored for this key: which keys are there makes more '
          'than 1000 cases',
        );
        continue;
      }
      final without = Info(
        node: at,
        implied: Kind.object,
        object: ObjectFacet(forbidden: {key}),
        constraint: true,
      );
      asking.add((key, at, names, without, present));
    }
    if (asking.isEmpty) return base;
    // Each case, as whether it has each key, in order: those without a key
    // first.
    var cases = [const <bool>[]];
    for (var i = 0; i < asking.length; i++) {
      cases = [
        for (final c in cases) ...[
          [...c, false],
          [...c, true],
        ],
      ];
    }
    final object = base.union == null ? base.object : null;
    Set<String> requiredIn(List<bool> c) => {
      ...?object?.required,
      for (var i = 0; i < c.length; i++)
        if (c[i]) ...?asking[i].$3,
    };
    Set<String> lackedIn(List<bool> c) => {
      for (var i = 0; i < c.length; i++)
        if (!c[i]) asking[i].$1,
    };
    // Whether the objects of [c] are among those of [d], by what the keys
    // ask: [d] leaves out the keys [c] does, requires those [c] does, and
    // meets the schemas [c] does.
    bool within(List<bool> c, List<bool> d) {
      final lacked = lackedIn(c);
      final required = requiredIn(c);
      for (var i = 0; i < d.length; i++) {
        final (key, _, names, _, _) = asking[i];
        final kept = !d[i]
            ? lacked.contains(key)
            : names == null
            ? c[i]
            : names.every(required.contains);
        if (!kept) return false;
      }
      return true;
    }

    // A case that requires a key it leaves out has no object; one whose
    // objects another's are among is left out (the first of those alike
    // kept).
    bool left(int i) {
      if (requiredIn(cases[i]).any(lackedIn(cases[i]).contains)) return true;
      for (var j = 0; j < cases.length; j++) {
        if (j != i &&
            within(cases[i], cases[j]) &&
            (j < i || !within(cases[j], cases[i]))) {
          return true;
        }
      }
      return false;
    }

    final kept = [
      for (var i = 0; i < cases.length; i++)
        if (!left(i)) cases[i],
    ];
    final variants = [
      for (final c in kept)
        () {
          final parts = [
            for (var i = 0; i < c.length; i++)
              c[i] ? asking[i].$5 : asking[i].$4,
          ];
          final present = c.indexOf(true);
          final at = asking[present < 0 ? 0 : present].$2;
          return Variant(at, meet(at, parts));
        }(),
    ];
    // The case without the keys and the one with them stay: two at least.
    final cased = _unionInfo(node, variants, false, null, passes: true);
    // Of other kinds too, the objects are read apart: a union of the classes,
    // of objects alone (no schema met with them widens them), and the values
    // of the other kinds, which pass the keys, that says its kinds where
    // [base] does: else the kinds of what it is met with narrow it.
    final kinds = base.effectiveKinds;
    if (base.union != null ||
        base.literals != null ||
        kinds & ~(Kind.object | Kind.nul) == 0) {
      return meet(node, [base, cased]);
    }
    Variant part(Info whole, int kinds) => Variant(
      node,
      restrict(whole, ValueSet(kinds: kinds))!.copyWith(doc: Doc.none),
    );
    return _partsLeft(
      node,
      base,
      [
        part(meet(node, [base, cased]), Kind.object),
        part(base, Kind.all & ~Kind.object),
      ],
      true,
      null,
      passes: !base.said,
    );
  }

  /// Whether the schema at [at], the `dependentSchemas` of [key], asks
  /// nothing of the objects [info] admits: none has the key, or it says
  /// only what no Dart type says or what none has ([_boundsOnly]).
  bool _asksNothingOf(Info info, String key, Node at) =>
      _neverHas(info, key) ||
      _boundsOnly(at, Kind.object, (k) => _neverHas(info, k)) != null;

  /// [parts] met: one schema admitting what all of them admit.
  Info meet(Node node, List<Info> parts) {
    var doc = Doc.none;
    var readOnly = false;
    var writeOnly = false;
    for (final p in parts) {
      doc = doc.orElse(p.doc);
      readOnly = readOnly || p.readOnly;
      writeOnly = writeOnly || p.writeOnly;
    }
    final constraining = [
      for (final p in parts)
        if (p.constraint || p.alias != null) p,
    ];
    if (constraining.isEmpty) {
      return Info(
        node: node,
        doc: doc,
        readOnly: readOnly,
        writeOnly: writeOnly,
      );
    }
    // A reference the other parts add nothing to stays a reference (without
    // null where they leave it out).
    for (final p in constraining) {
      if (p.alias == null) continue;
      if (!constraining.every((q) => identical(q, p) || !_adds(q, p))) {
        continue;
      }
      var result = p.copyWith(
        node: node,
        doc: doc,
        readOnly: readOnly,
        writeOnly: writeOnly,
      );
      // What the others have for an unevaluatedItems around them stays.
      for (final q in constraining) {
        if (!identical(q, p)) result = _withHolders(result, q.array);
      }
      if (p.admitsNull && constraining.any(_rejectsNull)) {
        return _withoutNull(result);
      }
      // A target that does not say its kinds passes the null others say.
      if (!p.admitsNull &&
          constraining.any((q) => _says(q) && q.admitsNull) &&
          constraining.every(_passesNull)) {
        return _addNull(result);
      }
      return result;
    }
    // Those the others add something to: the lowering sees whether it is
    // something of the Dart type.
    final refs = <Node>[];
    for (final p in constraining) {
      final alias = p.alias;
      if (alias != null && !refs.any((r) => r.key == alias.key)) {
        refs.add(alias);
      }
    }
    if (constraining.length == 1) {
      return constraining.single.copyWith(
        node: node,
        doc: doc,
        readOnly: readOnly,
        writeOnly: writeOnly,
      );
    }
    final unions = [
      for (final p in constraining)
        if (p.union != null) p,
    ];
    final plain = [
      for (final p in constraining)
        if (p.union == null) p,
    ];
    if (unions.isEmpty) {
      return _meetPlain(
        node,
        plain,
        doc,
        readOnly,
        writeOnly,
      ).copyWith(refs: refs);
    }
    var base = plain.isEmpty
        ? null
        : _meetPlain(node, plain, Doc.none, false, false);
    // Of a value several members of an anyOf admit, the keys they evaluate
    // together are not left to unevaluatedProperties: where they evaluate
    // different keys, one that asks something of them is ignored, as if it
    // were not there (one that admits every value asks nothing).
    final unevaluated = base?.object?.unevaluated;
    final asking = [
      for (final s in unevaluated ?? const <Node>[])
        if (_asksOfRest(s.value)) s,
    ];
    if (asking.isNotEmpty &&
        unions.any(
          (u) => !u.union!.exactlyOne && _evaluateApart(u.union!.variants),
        )) {
      for (final s in asking) {
        _diagnostics.warn(
          s.at,
          'unevaluatedProperties is ignored: which keys are left to it '
          'depends on which anyOf members match',
        );
      }
      base = base!.copyWith(
        object: base.object!.withUnevaluated(null),
        meets: base.meets,
      );
    }
    // The values of the kinds the other parts say that a union of members
    // of some kinds only does not admit pass it (kanagata's `passing`).
    final said = _saidKinds(constraining);
    // Of an array several members of an anyOf admit, the items the
    // contains of each match are evaluated, for the unevaluatedItems beside
    // them.
    final items = base?.array?.unevaluated;
    final spread = items != null && items.isNotEmpty;
    List<Variant> passed(Info u) {
      final union = u.union!;
      var variants = union.variants;
      if (union.passes && said != null) {
        final others = said & ~u.effectiveKinds;
        variants = [for (final v in variants) ..._passing(v, others, node)];
      }
      if (spread && !union.exactlyOne) variants = _spreadHolders(variants);
      return variants;
    }

    var variants = passed(unions.first);
    for (final other in unions.skip(1)) {
      variants = [
        for (final a in variants)
          for (final b in passed(other))
            Variant(a.member, meet(a.member, [a.info, b.info])),
      ];
    }
    // A union met first (what a schema admits, met with the parts of an
    // if / then / else or the classes of its dependent keys) keeps its
    // fields first; one beside the schema's own keywords, its last.
    final first = parts.first.union != null;
    final met = <Variant>[];
    for (final v in variants) {
      var info = base == null || !_adds(base, v.info)
          ? _withHolders(v.info, base?.array)
          : meet(v.member, first ? [v.info, base] : [base, v.info]);
      if (base != null && info.admitsNull && _rejectsNull(base)) {
        info = _withoutNull(info);
      }
      // The values the member's not lists of the kinds it passes, where what
      // it is met with says them.
      final nots = _passedNotsOf(v.member);
      if (base != null && nots.isNotEmpty) {
        info = _leavePassedOut(node, info, nots).$1;
      }
      if (!info.isNever) met.add(Variant(v.member, info, keys: v.keys));
    }
    // Met with values the schema lists, a value two members of its oneOf
    // admit is in none.
    if (base != null &&
        base.literals != null &&
        unions.length == 1 &&
        unions.single.union!.exactlyOne) {
      final shared = [
        for (final v in _shared(met))
          if (!v.info.isNever) v,
      ];
      met
        ..clear()
        ..addAll(shared);
    }
    // One member left is that member, the schema's.
    if (met.length == 1) {
      return met.single.info.copyWith(
        node: node,
        doc: doc.orElse(met.single.info.doc),
        readOnly: readOnly || met.single.info.readOnly,
        writeOnly: writeOnly || met.single.info.writeOnly,
        refs: refs,
      );
    }
    return _unionInfo(
      node,
      met,
      unions.every((u) => u.union!.exactlyOne),
      unions.first.union!.discriminator,
      doc: doc,
      readOnly: readOnly,
      writeOnly: writeOnly,
      passes: constraining.every((p) => !_says(p)),
      ofKinds: unions.every((u) => u.union!.ofKinds),
    ).copyWith(refs: refs);
  }

  /// [info], met with a schema whose array facet is [from] but adds
  /// nothing to it, with what [from] has for an `unevaluatedItems` around
  /// them and of the `contains` no Dart type says (the same schema
  /// otherwise: [Info.meets] kept).
  static Info _withHolders(Info info, ArrayFacet? from) {
    if (from == null || !from.holds) return info;
    final union = info.union;
    if (union != null) {
      return info.copyWith(
        union: UnionFacet(
          [
            for (final v in union.variants)
              Variant(v.member, _withHolders(v.info, from), keys: v.keys),
          ],
          exactlyOne: union.exactlyOne,
          discriminator: union.discriminator,
          passes: union.passes,
          ofKinds: union.ofKinds,
        ),
        meets: info.meets,
      );
    }
    if (info.effectiveKinds & Kind.array == 0) return info;
    return info.copyWith(
      array: (info.array ?? ArrayFacet()).withHoldersOf(from),
      meets: info.meets,
    );
  }

  /// [variants], members of an anyOf, each with the `contains` of the
  /// others among its branch holders: of an array several admit, each
  /// evaluates the items it matches.
  static List<Variant> _spreadHolders(List<Variant> variants) {
    var all = const <Node>[];
    for (final v in variants) {
      all = ArrayFacet.joinNodes(all, _holdersIn(v.info));
    }
    if (all.isEmpty) return variants;
    return [
      for (final v in variants)
        Variant(v.member, _withBranchHolders(v.info, all), keys: v.keys),
    ];
  }

  /// The holders of [info] and its variants (see [ArrayFacet.holders]).
  static List<Node> _holdersIn(Info info) {
    final union = info.union;
    if (union != null) {
      var all = const <Node>[];
      for (final v in union.variants) {
        all = ArrayFacet.joinNodes(all, _holdersIn(v.info));
      }
      return all;
    }
    final array = info.array;
    if (array == null || info.effectiveKinds & Kind.array == 0) {
      return const [];
    }
    return ArrayFacet.joinNodes(array.holders, array.branchHolders);
  }

  /// [info] with [holders] among the branch holders of each of its
  /// variants that admits arrays (the same schema otherwise: [Info.meets]
  /// kept).
  static Info _withBranchHolders(Info info, List<Node> holders) {
    final union = info.union;
    if (union != null) {
      return info.copyWith(
        union: UnionFacet(
          [
            for (final v in union.variants)
              Variant(
                v.member,
                _withBranchHolders(v.info, holders),
                keys: v.keys,
              ),
          ],
          exactlyOne: union.exactlyOne,
          discriminator: union.discriminator,
          passes: union.passes,
          ofKinds: union.ofKinds,
        ),
        meets: info.meets,
      );
    }
    if (info.effectiveKinds & Kind.array == 0) return info;
    final array = info.array ?? ArrayFacet();
    final own = {for (final h in array.holders) h.key};
    final others = [
      for (final h in holders)
        if (!own.contains(h.key)) h,
    ];
    if (others.isEmpty) return info;
    return info.copyWith(
      array: array.withBranchHolders(others),
      meets: info.meets,
    );
  }

  /// Whether two members of an anyOf that admit objects evaluate keys
  /// apart: each evaluates a key the other does not, so that of an object
  /// both admit, neither evaluates every key they do together. (Where the
  /// keys one evaluates are among another's, an object both admit is the
  /// other's, with the keys it evaluates.)
  static bool _evaluateApart(List<Variant> variants) {
    final objects = [
      for (final v in variants)
        if (v.info.effectiveKinds & Kind.object != 0) _evaluation(v.info),
    ];
    for (var i = 0; i < objects.length; i++) {
      for (var j = i + 1; j < objects.length; j++) {
        if (_beyond(objects[i], objects[j]) &&
            _beyond(objects[j], objects[i])) {
          return true;
        }
      }
    }
    return false;
  }

  /// The keys [info] evaluates: those its properties name, those its
  /// patterns match, or every key.
  static ({Set<String> keys, Set<String> patterns, bool all}) _evaluation(
    Info info,
  ) {
    final union = info.union;
    if (union != null) {
      final keys = <String>{};
      final patterns = <String>{};
      var all = false;
      for (final v in union.variants) {
        final e = _evaluation(v.info);
        keys.addAll(e.keys);
        patterns.addAll(e.patterns);
        all = all || e.all;
      }
      return (keys: keys, patterns: patterns, all: all);
    }
    final object = info.object;
    if (object == null) return (keys: const {}, patterns: const {}, all: false);
    return (
      keys: object.properties.keys.toSet(),
      patterns: {for (final (p, _) in object.patterns) p},
      all: object.evaluatesAll,
    );
  }

  /// Whether [a] evaluates a key [b] does not.
  static bool _beyond(
    ({Set<String> keys, Set<String> patterns, bool all}) a,
    ({Set<String> keys, Set<String> patterns, bool all}) b,
  ) {
    if (b.all) return false;
    if (a.all || !b.patterns.containsAll(a.patterns)) return true;
    return a.keys.any(
      (k) =>
          !b.keys.contains(k) &&
          !b.patterns.any((p) => _matchesPattern(p, k) == true),
    );
  }

  /// Whether [info] says the value is not `null`.
  static bool _rejectsNull(Info info) {
    if (info.union != null) return !info.admitsNull;
    if (!info.said) return false;
    return !info.admitsNull;
  }

  /// Whether `null` passes [info] met with a schema that says it: one that
  /// says its kinds admits it, one that does not asks nothing of it but
  /// where a `not` leaves it out.
  static bool _passesNull(Info info) =>
      _says(info) ? info.admitsNull : info.kinds & Kind.nul != 0;

  /// [info] without `null` (the same schema otherwise: [Info.meets] kept).
  static Info _withoutNull(Info info) {
    final union = info.union;
    if (union != null) {
      return info.copyWith(
        kinds: info.kinds & ~Kind.nul,
        meets: info.meets,
        union: UnionFacet(
          [
            for (final v in union.variants)
              if (v.info.effectiveKinds & ~Kind.nul != 0)
                Variant(
                  v.member,
                  v.info.admitsNull ? _withoutNull(v.info) : v.info,
                  keys: v.keys,
                ),
          ],
          exactlyOne: union.exactlyOne,
          discriminator: union.discriminator,
          passes: union.passes,
          ofKinds: union.ofKinds,
        ),
      );
    }
    final literals = info.literals;
    return info.copyWith(
      kinds: info.effectiveKinds & ~Kind.nul,
      said: true,
      literals: literals == null ? null : [for (final v in literals) ?v],
      meets: info.meets,
    );
  }

  /// Whether [base] says anything of the values [target] admits that
  /// [target] does not (but that they are not `null`).
  bool _adds(Info base, Info target) {
    if (!base.constraint && base.alias == null) return false;
    if (base.alias != null &&
        target.alias != null &&
        base.alias!.key == target.alias!.key) {
      return false;
    }
    if (base.union != null) return true;
    final kinds = target.effectiveKinds & ~Kind.nul;
    if (base.kinds & kinds != kinds) return true;
    if (!base.said &&
        !target.said &&
        Info.unsaid(
                  base.kinds & target.kinds,
                  base.implied | target.implied,
                  base.keyed | target.keyed,
                ) &
                ~Kind.nul !=
            Info.unsaid(target.kinds, target.implied, target.keyed) &
                ~Kind.nul) {
      // Keywords of another kind make the value that kind too.
      return true;
    }
    if (base.said &&
        !target.said &&
        base.kinds & target.kinds & ~Kind.nul != kinds) {
      // Next to the kinds the base says, the target's keywords ask only of
      // their own: the others pass them.
      return true;
    }
    final bl = base.literals;
    if (bl != null) {
      final tl = target.literals;
      if (tl == null) return true;
      if (!tl.every((v) => v == null || bl.any((w) => jsonEquals(v, w)))) {
        return true;
      }
    }
    // Values the target lists that the base's bounds leave out.
    final check = base.admits;
    final listed = target.literals;
    if (check != null &&
        listed != null &&
        listed.any((v) => v != null && !check(v))) {
      return true;
    }
    // What a union admits is what its members do.
    final union = target.union;
    if (union != null) return union.variants.any((v) => _adds(base, v.info));
    final ba = base.array;
    final tl = target.literals;
    if (ba != null &&
        kinds & Kind.array != 0 &&
        target.array == null &&
        tl != null) {
      // Listed arrays: what their lengths pass.
      if (ba.prefix.isNotEmpty ||
          ba.closed ||
          ba.items.isNotEmpty ||
          ba.contains.isNotEmpty ||
          ba.within.isNotEmpty ||
          ba.anyOf.isNotEmpty ||
          (ba.unevaluated?.isNotEmpty ?? false) ||
          ba.matchless) {
        return true;
      }
      if (!tl.every(ba.counts)) return true;
    } else if (ba != null && kinds & Kind.array != 0) {
      final ta = target.array;
      if (ta == null) return true;
      if (ba.prefix.isNotEmpty || ba.closed) return true;
      // A maxItems that makes the target's contains said ([_mergeArrays]).
      if (ba.maxItems != null && ta.unsaid.any(_containsOnce)) return true;
      if (ba.contains.isNotEmpty ||
          ba.within.isNotEmpty ||
          ba.anyOf.isNotEmpty ||
          ba.matchless) {
        return true;
      }
      // An unevaluatedItems types the items past those the target
      // evaluates, where it does not evaluate every item.
      if ((ba.unevaluated?.isNotEmpty ?? false) && !ta.evaluatesAll) {
        return true;
      }
      if (ba.items.isNotEmpty &&
          !ba.items.every((s) => ta.items.any((t) => t.key == s.key))) {
        return true;
      }
    }
    if (base.doubleFormat && !target.doubleFormat && kinds & Kind.number != 0) {
      return true;
    }
    if (base.binary && !target.binary && kinds & Kind.string != 0) return true;
    final bo = base.object;
    if (bo == null || bo.isEmpty || kinds & Kind.object == 0) return false;
    final to = target.object;
    if (to == null) return true;
    if (!to.required.containsAll(bo.required)) return true;
    if (!to.forbidden.containsAll(bo.forbidden)) return true;
    if (bo.closed || bo.patterns.isNotEmpty || bo.names.isNotEmpty) {
      return true;
    }
    // Counts that say which of the target's keys are there.
    if (bo.minProperties != null || bo.maxProperties != null) {
      final met = _mergeObjects(to, bo);
      final keys = {...to.properties.keys, ...to.required};
      final before = to.counted(keys, to.required);
      final after = met.counted(keys, met.required);
      if (after == null || before == null || !before.same(after)) return true;
    }
    if (bo.additional != null && bo.additional!.isNotEmpty) return true;
    // An unevaluatedProperties types the keys the target does not evaluate,
    // where it does not evaluate every key: `false` closes the class.
    final bu = bo.unevaluated;
    if (bu != null && bu.isNotEmpty && !to.evaluatesAll) return true;
    // Compared again inside itself (recursive schemas), it adds nothing
    // the comparison under way does not find.
    final pair = '${identity(base)} → ${identity(target)}';
    if (!_comparing.add(pair)) return false;
    try {
      for (final entry in bo.properties.entries) {
        final tp = to.properties[entry.key];
        if (tp == null) return true;
        // A value restricted, or one of parts, is not the target's.
        if (!entry.value.plain || !tp.plain) return true;
        for (final s in entry.value.schemas) {
          if (tp.schemas.any((t) => t.key == s.key)) continue;
          final si = _readNow(() => analyze(s));
          final ti = _readNow(() => meetNodes(s, tp.schemas));
          // One that cannot be read yet ([_readNow]) may add anything.
          if (si == null || ti == null) return true;
          if (si.readOnly != ti.readOnly || si.writeOnly != ti.writeOnly) {
            return true;
          }
          if (_adds(si, ti)) return true;
        }
      }
      return false;
    } finally {
      _comparing.remove(pair);
    }
  }

  /// The pairs [_adds] is comparing.
  final Set<String> _comparing = {};

  /// What [info] is the schema of, as a key.
  String identity(Info info) => switch (info) {
    Info(alias: final alias?) => cacheKey(alias),
    Info(meets: final meets?) => meets,
    _ => cacheKey(info.node),
  };

  Info _meetPlain(
    Node node,
    List<Info> parts,
    Doc doc,
    bool readOnly,
    bool writeOnly,
  ) {
    var kinds = Kind.all;
    var said = false;
    var typed = Kind.all;
    var implied = 0;
    var keyed = 0;
    List<Object?>? literals;
    ObjectFacet? object;
    ArrayFacet? array;
    var doubleFormat = false;
    var binary = false;
    final checks = [for (final p in parts) ?p.admits];
    bool all(Object? v) => checks.every((check) => check(v));
    final admits = checks.isEmpty
        ? null
        : checks.length == 1
        ? checks.single
        : all;
    for (final p in parts) {
      // One that does not say its kinds passes those its `not` leaves.
      kinds &= p.kinds;
      if (p.said) said = true;
      typed &= p.typed;
      implied |= p.implied;
      keyed |= p.keyed;
      final pl = p.literals;
      if (pl != null) {
        literals = literals == null
            ? [...pl]
            : [
                for (final v in literals)
                  if (pl.any((w) => jsonEquals(v, w))) v,
              ];
      }
      final po = p.object;
      if (po != null) {
        object = object == null ? po : _mergeObjects(object, po);
      }
      final pa = p.array;
      if (pa != null) {
        array = array == null ? pa : _mergeArrays(array, pa);
      }
      doubleFormat = doubleFormat || p.doubleFormat;
      binary = binary || p.binary;
    }
    if (literals != null) {
      literals = [
        for (final v in literals)
          if (Kind.of(v) & kinds != 0 && (admits == null || admits(v))) v,
      ];
      var k = 0;
      for (final v in literals) {
        k |= Kind.of(v);
      }
      kinds &= k;
      said = true;
    }
    if (object != null && _noObject(object)) {
      (:kinds, :said, :implied, :keyed) = _withoutObjects(
        kinds,
        said,
        implied,
        keyed,
      );
    }
    return _counted(
      Info(
        node: node,
        kinds: kinds,
        said: said,
        typed: typed,
        implied: implied,
        keyed: keyed,
        literals: literals,
        object: object,
        array: array,
        doubleFormat: doubleFormat,
        binary: binary,
        doc: doc,
        readOnly: readOnly,
        writeOnly: writeOnly,
        constraint: true,
        admits: admits,
      ),
    );
  }

  /// [info] without the arrays and objects it lists that its array and
  /// object facets do not admit ([_shapeAdmits]): arrays of more or fewer
  /// items than the counts `minItems` and `maxItems` say, and those a
  /// `contains` every item matches, `uniqueItems` or an `unevaluatedItems`
  /// beside a `contains` give, or with an item its position does not admit;
  /// objects without a key it requires, with one it forbids or closes the
  /// object to, of more or fewer keys than it admits, or with a value its
  /// property, pattern or `additionalProperties` does not admit.
  Info _counted(Info info) {
    final literals = info.literals;
    final array = info.array;
    if (literals == null || (array == null && info.object == null)) {
      return info;
    }
    bool admitted(Object? v) =>
        (array?.counts(v) ?? true) && _shapeAdmits(info, v);
    if (literals.every(admitted)) return info;
    final kept = [
      for (final v in literals)
        if (admitted(v)) v,
    ];
    var k = 0;
    for (final v in kept) {
      k |= Kind.of(v);
    }
    return info.copyWith(
      kinds: info.kinds & k,
      literals: kept,
      meets: info.meets,
    );
  }

  /// Whether no object meets [object]: it requires a key it closes the
  /// object to, or more keys than it admits.
  static bool _noObject(ObjectFacet object) {
    if (object.closed && !object.allowed!.containsAll(object.required)) {
      return true;
    }
    if (object.required.any(object.forbidden.contains)) return true;
    // Closed beyond its patterns: a key it requires is named.
    if (object.closedBeyondPatterns &&
        object.required.any(
          (k) =>
              !object.properties.containsKey(k) &&
              object.patterns.every((p) => _matchesPattern(p.$1, k) == false),
        )) {
      return true;
    }
    final keys = object.closed
        ? object.allowed!
        : {...object.properties.keys, ...object.required};
    return object.countsAdmitNone(keys, object.required);
  }

  /// The kinds of a schema that admits no object of the kinds it has.
  static ({int kinds, bool said, int implied, int keyed}) _withoutObjects(
    int kinds,
    bool said,
    int implied,
    int keyed,
  ) {
    if (said) {
      return (
        kinds: kinds & ~Kind.object,
        said: said,
        implied: implied,
        keyed: keyed,
      );
    }
    if (Info.several(keyed)) {
      // The other kinds its keywords are of: one, where they are no more
      // several.
      final left = keyed & ~Kind.object;
      if (Info.several(left)) {
        return (
          kinds: kinds,
          said: said,
          implied: implied & ~Kind.object,
          keyed: left,
        );
      }
      return (kinds: kinds, said: said, implied: left, keyed: 0);
    }
    final left = implied & ~Kind.object;
    // Only objects, by its keywords: no value.
    if (left == 0) return (kinds: 0, said: true, implied: left, keyed: 0);
    return (
      kinds: kinds,
      said: said,
      implied: left,
      keyed: keyed & ~Kind.object,
    );
  }

  /// The schemas [o] gives the value of [key], a key it declares no
  /// property for: those of the patterns it matches, else
  /// `additionalProperties`'; `null` where Dart cannot read whether a
  /// pattern matches it.
  static List<Node>? othersAt(ObjectFacet o, String key) {
    final matches = [
      for (final (pattern, _) in o.patterns) _matchesPattern(pattern, key),
    ];
    if (matches.contains(null)) return null;
    return [
      for (final (i, (_, s)) in o.patterns.indexed)
        if (matches[i]!) s,
      if (!matches.contains(true)) ...?o.additional,
    ];
  }

  /// [object] as it is where its `maxProperties` is 0: closed to every key.
  static ObjectFacet _keyless(ObjectFacet object) {
    if (object.maxProperties != 0) return object;
    return ObjectFacet(
      required: object.required,
      closed: true,
      allowed: const {},
      hasPropertiesKeyword: object.hasPropertiesKeyword,
      forbidden: object.forbidden,
      minProperties: object.minProperties,
      minPropertiesAt: object.minPropertiesAt,
      maxProperties: 0,
      maxPropertiesAt: object.maxPropertiesAt,
      names: object.names,
    );
  }

  ObjectFacet _mergeObjects(ObjectFacet a, ObjectFacet b) {
    final properties = <String, PropertyFacet>{};
    void add(String key, PropertyFacet facet) {
      final existing = properties[key];
      properties[key] = existing == null ? facet : existing.meet(facet);
    }

    // A key one declares has the value the other gives the keys it does
    // not ([othersAt]); one whose pattern Dart cannot read gives it none.
    for (final entry in a.properties.entries) {
      add(entry.key, entry.value);
      if (!b.properties.containsKey(entry.key)) {
        add(entry.key, PropertyFacet(othersAt(b, entry.key) ?? const []));
      }
    }
    for (final entry in b.properties.entries) {
      add(entry.key, entry.value);
      if (!a.properties.containsKey(entry.key)) {
        add(entry.key, PropertyFacet(othersAt(a, entry.key) ?? const []));
      }
    }
    final closed = a.closed || b.closed;
    Set<String>? allowed;
    if (a.closed && b.closed) {
      allowed = a.allowed!.intersection(b.allowed!);
    } else if (a.closed) {
      allowed = a.allowed;
    } else if (b.closed) {
      allowed = b.allowed;
    }
    if (allowed != null) {
      final keep = allowed;
      properties.removeWhere((name, _) => !keep.contains(name));
    }
    // One closed beyond its patterns admits no key the other declares that
    // it names in neither.
    final forbidden = {...a.forbidden, ...b.forbidden};
    for (final o in [a, b]) {
      if (!o.closedBeyondPatterns) continue;
      for (final key in [...properties.keys]) {
        if (o.properties.containsKey(key) ||
            o.patterns.any((p) => _matchesPattern(p.$1, key) != false)) {
          continue;
        }
        properties.remove(key);
        forbidden.add(key);
      }
    }
    final additional = a.additional == null && b.additional == null
        ? null
        : [...?a.additional, ...?b.additional];
    // A key one's pattern matches has the value the other's
    // `additionalProperties` gives it where the other has no pattern (one
    // it has may match the key too, which Dart cannot tell).
    final patterns = <(String, Node)>[];
    void addPattern(String pattern, Node s) {
      if (!patterns.any((e) => e.$1 == pattern && e.$2.key == s.key)) {
        patterns.add((pattern, s));
      }
    }

    for (final (o, other) in [(a, b), (b, a)]) {
      for (final (pattern, s) in o.patterns) {
        addPattern(pattern, s);
        if (other.patterns.isEmpty) {
          for (final x in other.additional ?? const <Node>[]) {
            addPattern(pattern, x);
          }
        }
      }
    }
    // Of a count both say, the one that admits fewest objects, and where it
    // is said: the first's where they are alike.
    final aMin = a.minProperties;
    final bMin = b.minProperties;
    final minOfB = bMin != null && (aMin == null || bMin > aMin);
    final aMax = a.maxProperties;
    final bMax = b.maxProperties;
    final maxOfB = bMax != null && (aMax == null || bMax < aMax);
    return _keyless(
      ObjectFacet(
        properties: properties,
        required: {...a.required, ...b.required},
        additional: closed ? null : additional,
        // The `unevaluatedProperties` of [a] types the keys [b] evaluates
        // none of ([b] has its own in [ObjectFacet.additional] already).
        unevaluated: closed || b.evaluatesAll ? null : a.unevaluated,
        closed: closed,
        allowed: allowed,
        patterns: patterns,
        closedBeyondPatterns: a.closedBeyondPatterns || b.closedBeyondPatterns,
        hasPropertiesKeyword: a.hasPropertiesKeyword || b.hasPropertiesKeyword,
        forbidden: forbidden,
        minProperties: minOfB ? bMin : aMin,
        minPropertiesAt: minOfB ? b.minPropertiesAt : a.minPropertiesAt,
        maxProperties: maxOfB ? bMax : aMax,
        maxPropertiesAt: maxOfB ? b.maxPropertiesAt : a.maxPropertiesAt,
        names: [...a.names, ...b.names],
      ),
    );
  }

  /// Whether [key] matches [pattern] (a `patternProperties` key); `null`
  /// where Dart cannot read the pattern.
  static bool? _matchesPattern(String pattern, String key) {
    try {
      return RegExp(pattern, unicode: true).hasMatch(key);
    } on FormatException {
      return null;
    }
  }

  ArrayFacet _mergeArrays(ArrayFacet a, ArrayFacet b) {
    int? atLeast(int? x, int? y) =>
        x == null ? y : (y == null ? x : (x > y ? x : y));
    int? atMost(int? x, int? y) =>
        x == null ? y : (y == null ? x : (x < y ? x : y));
    // A closed tuple has no item past its prefix: the other's prefix items
    // past it are none.
    var length = a.prefix.length > b.prefix.length
        ? a.prefix.length
        : b.prefix.length;
    final end = atMost(
      a.closed ? a.prefix.length : null,
      b.closed ? b.prefix.length : null,
    );
    if (end != null && end < length) length = end;
    final prefix = <List<Node>>[
      for (var i = 0; i < length; i++)
        [
          if (i < a.prefix.length) ...a.prefix[i] else ...a.items,
          if (i < b.prefix.length) ...b.prefix[i] else ...b.items,
        ],
    ];
    var closed = a.closed || b.closed;
    var items = [...a.items, ...b.items];
    // Items of both that meet nowhere admit no item past the prefix.
    bool none(List<Node> schemas) =>
        _readNow(() => meetNodes(schemas.first, schemas))?.isNever ?? false;
    if (!closed && a.items.isNotEmpty && b.items.isNotEmpty && none(items)) {
      items = [];
      closed = true;
    }
    // Nor past a position whose schemas meet nowhere.
    var maxItems = atMost(a.maxItems, b.maxItems);
    for (var i = 0; i < prefix.length; i++) {
      if (prefix[i].length > 1 && none(prefix[i])) {
        maxItems = atMost(maxItems, i);
        break;
      }
    }
    final minItems = atLeast(a.minItems, b.minItems);
    var unsaid = ArrayFacet.joinNodes(a.unsaid, b.unsaid);
    var contains = [...a.contains, ...b.contains];
    // A contains of one item at least that its schema's own keywords left
    // unsaid is said in the closed tuple they make met (see [_contains]).
    final matchless = a.matchless || b.matchless;
    final tuple =
        !matchless &&
        (closed || maxItems != null) &&
        !(maxItems != null && maxItems < (minItems ?? 0)) &&
        !(closed && (minItems ?? 0) > prefix.length);
    if (tuple) {
      contains = [...contains, ...unsaid.where(_containsOnce)];
      unsaid = [...unsaid.where((c) => !_containsOnce(c))];
    }
    return ArrayFacet(
      items: items,
      prefix: prefix,
      closed: closed,
      evaluatesRest: a.evaluatesRest || b.evaluatesRest,
      // The `unevaluatedItems` of [a] types the items past the prefix where
      // [b] evaluates none of them ([b]'s own types its items already).
      unevaluated: closed || b.evaluatesAll ? null : a.unevaluated,
      holders: ArrayFacet.joinNodes(a.holders, b.holders),
      branchHolders: ArrayFacet.joinNodes(a.branchHolders, b.branchHolders),
      unsaid: unsaid,
      said: {...a.said, ...b.said},
      anyOf: [...a.anyOf, ...b.anyOf],
      minItems: minItems,
      maxItems: maxItems,
      contains: contains,
      within: [...a.within, ...b.within],
      matchless: matchless,
    );
  }

  /// Whether [keyword], a `contains` [ArrayFacet.unsaid] lists, asks for one
  /// matching item at least, with no `maxContains` beside it ([_once]).
  bool _containsOnce(Node keyword) => _once.contains(keyword.key);

  /// The keys of the `contains` [_contains] leaves unsaid that ask for one
  /// matching item at least, with no `maxContains` beside them.
  final _once = <String>{};
}

/// How a schema reads its `if` / `then` / `else` (`Analyzer._conditionalOf`):
/// `else` for the values `if` does not admit, where a Dart type says them
/// ([refuted]), else for every value; and the kinds each part can be at
/// most, where `if` admits the value ([first]) and where it does not
/// ([second]).
final class const _Conditional(
  final ValueSet? refuted,
  final int first,
  final int second, {

  /// Whether `else` is read for every value where some value is of a kind
  /// it admits: values `if` admits that `then` does not are typed too.
  required final bool everyValue,
});

/// What a schema evaluates of the items of an array wherever it matches
/// (kanagata's `Evaluated`, for items): the first [length], every one
/// ([rest]), those the `contains` of the schemas [contained] match; and
/// what its `oneOf` / `anyOf` members evaluate where they match
/// ([branches]).
final class _ItemsEvaluated {
  int length = 0;
  bool rest = false;
  final List<Node> contained = [];
  final List<_ItemsEvaluated> branches = [];

  /// Adds what [other] evaluates.
  void add(_ItemsEvaluated other) {
    if (other.length > length) length = other.length;
    rest = rest || other.rest;
    contained.addAll(other.contained);
    branches.addAll(other.branches);
  }
}

/// The item schemas and the schemas with `contains` an [ItemRule] reads,
/// by id and key.
final class _ItemIds {
  /// The item schemas, by id.
  final List<Node> nodes = [];

  /// The schemas with `contains`, by key.
  final Map<String, Node> holders = {};

  final Map<String, int> _ids = {};

  /// The id of the item schema [node].
  int of(Node node) => _ids.putIfAbsent(node.key, () {
    nodes.add(node);
    return nodes.length - 1;
  });
}

/// The location of member [token] of [node], as reported.
String childAt(Node node, String token) => node.child(token).at;

/// Accepts a `$schema` or `jsonSchemaDialect` that names the dialect igata
/// reads: JSON Schema 2020-12, or the OAS dialect built on it. Another
/// dialect's keywords mean other things (draft-07's array `items`), so it is
/// an error.
void readDialect(String at, Object? id) {
  final text = '$id';
  if (text.startsWith('https://spec.openapis.org/oas/3.1/dialect/') ||
      text.startsWith('https://spec.openapis.org/oas/3.2/dialect/') ||
      text.replaceFirst(RegExp(r'#$'), '') ==
          'https://json-schema.org/draft/2020-12/schema') {
    return;
  }
  throw GenerateError(
    at,
    '${id is String ? '"$id"' : text} is a dialect igata does not read: it '
    'reads JSON Schema 2020-12, the OAS dialect',
  );
}

/// Whether keyword [k] says nothing of the values a schema admits.
bool _isAnnotation(String k) => _annotations.contains(k) || k.startsWith('x-');

/// Whether keyword [k] is an annotation in kanagata's narrow sense: one
/// that neither identifies a schema nor chooses a view.
bool _isPlainAnnotation(String k) =>
    _plainAnnotations.contains(k) || k.startsWith('x-');

const _plainAnnotations = {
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
};

/// Keywords that say nothing of the values a schema admits.
const _annotations = {
  'title',
  'description',
  'default',
  'example',
  'examples',
  'deprecated',
  'readOnly',
  'writeOnly',
  'format',
  r'$comment',
  r'$id',
  r'$anchor',
  r'$dynamicAnchor',
  r'$schema',
  r'$defs',
  'definitions',
  'externalDocs',
  'xml',
  'discriminator',
  'contentEncoding',
  'contentMediaType',
  'contentSchema',
  'nullable',
};

/// The keywords that make a value without `type` an object, as `type` would,
/// in a 3.0 Schema Object and in JSON Schema 2020-12 (3.1, 3.2). So do a
/// `maxProperties` of 0 and an `unevaluatedProperties` that nothing beside
/// it evaluates for (see `Analyzer._own`).
const _objectTyping30 = ['properties', 'required', 'additionalProperties'];
const _objectTyping31 = [..._objectTyping30, 'patternProperties'];

/// The keywords of objects that the object facet reads and that do not make
/// a value an object.
const _objectAsking30 = ['minProperties', 'maxProperties'];
const _objectAsking31 = [
  ..._objectAsking30,
  'unevaluatedProperties',
  'propertyNames',
];

/// The keywords that make a value without `type` an array, as `type` would.
/// So does an `unevaluatedItems` that nothing beside it evaluates for.
const _arrayTyping30 = ['items', 'minItems', 'maxItems'];
const _arrayTyping31 = [..._arrayTyping30, 'prefixItems'];

/// The keywords of arrays that the array facet reads and that do not make a
/// value an array.
const _arrayAsking30 = ['uniqueItems'];
const _arrayAsking31 = ['uniqueItems', 'contains', 'unevaluatedItems'];

/// The keywords beside which `unevaluatedProperties` is not
/// `additionalProperties`: they evaluate properties too.
const _evaluating = [
  r'$ref',
  r'$dynamicRef',
  'allOf',
  'oneOf',
  'anyOf',
  'if',
  'dependentSchemas',
];

/// The keywords beside which `unevaluatedItems` is not `items`.
const _evaluatingItems = [..._evaluating, 'contains'];

/// The keywords of objects that make a schema of several kinds an object
/// too, though not one of one kind (kanagata's `makes: member`).
const _objectMember = [
  'dependentRequired',
  'dependentSchemas',
  'propertyNames',
];

/// The keywords of strings and of numbers.
const _stringKeywords = ['pattern', 'minLength', 'maxLength'];
const _numberKeywords = [
  'minimum',
  'maximum',
  'exclusiveMinimum',
  'exclusiveMaximum',
  'multipleOf',
];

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
