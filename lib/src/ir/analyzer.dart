/// Stage 1: reads schemas into [Info]s.
///
/// [Analyzer] is what reads a schema with what the schemas it meets admit:
/// its parts met ([Analyzer.meet]), kept to a set of values
/// ([Analyzer.restrict]), and what its `oneOf`, `if` / `then` / `else`,
/// `not` and dependent keys leave of that, one in terms of the others.
/// What is read from the document alone is in the libraries under
/// `analyzer/`, each of one concern: references (`references.dart`), the
/// `if` / `then` / `else` a Dart type says (`conditionals.dart`), what
/// evaluates the keys and items left to `unevaluatedProperties` /
/// `unevaluatedItems` (`evaluations.dart`), `contains` (`contains.dart`),
/// the members of unions (`union_members.dart`) and keywords
/// (`keywords.dart`); what [Info]s and facets become without reading a
/// schema is in `infos.dart` and `facets.dart`.
library;

import '../diagnostics.dart';
import '../loader/document.dart';
import 'analyzer/conditionals.dart';
import 'analyzer/contains.dart';
import 'analyzer/evaluations.dart';
import 'analyzer/facets.dart';
import 'analyzer/infos.dart';
import 'analyzer/keywords.dart';
import 'analyzer/references.dart';
import 'analyzer/union_members.dart';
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

  /// In 3.1 and 3.2, read `format: binary` as bytes, as 3.0 does.
  final bool binaryFormat = false,
}) {
  /// What schemas do not admit, as their keywords say it.
  late final Refuter refuter = Refuter(document, looseNullable: looseNullable);

  late final References _references = References(document, refuter);

  late final Conditionals _conditionals = Conditionals(document, refuter);

  late final Evaluations _evaluations = Evaluations(
    document,
    refuter,
    _conditionals,
    _references,
  );

  late final Contains _contains = Contains(
    document,
    refuter,
    _conditionals,
    _evaluations,
  );

  late final UnionMembers _unionMembers = UnionMembers(
    document,
    refuter,
    _references,
  );

  final Map<String, Info> _cache = {};
  final List<String> _stack = [];

  /// The schemas a `$ref` reaches by a JSON Pointer, by node key: the
  /// pointer's last token names one in no named schema (`Lowering`).
  final Set<String> pointedAt = {};

  /// The schemas being read with the `if` / `then` / `else` that decides
  /// what is left to their `unevaluatedProperties` / `unevaluatedItems` read
  /// part by part ([_readPerPart]), by key ([cacheKey]).
  final Set<String> _perPart = {};

  /// The schemas whose `if` / `then` / `else` is ignored alone (see
  /// [Conditionals.of]) and what the schema they are in admits does not
  /// read ([_decided]), by the key of that schema ([cacheKey]): its own, and
  /// those of the schemas its `allOf` lists in it, which read the same
  /// value. A schema it is in the `allOf` of reads them again.
  final Map<String, List<Node>> _unread = {};

  /// The schemas whose `not` no Dart type says alone ([_not], [_notValues])
  /// and what the schema they are in admits does not apply either
  /// ([_applyNot]), by the key of that schema ([cacheKey]): its own, and
  /// those of the schemas it is read with (its `allOf` members, the targets
  /// of its references). A schema it is read with applies them again.
  final Map<String, List<Node>> _ignoredNots = {};

  /// The schemas whose own `not` [_not] or [_notValues] ignores, by key.
  final Set<String> _notIgnoredAt = {};

  /// The pairs [_adds] is comparing.
  final Set<String> _comparing = {};

  /// While [speculate] runs: how to take back what [analyze] and [_decide]
  /// keep, in order.
  List<void Function()>? _undo;

  OasVersion get _version => document.version;

  Diagnostics get _diagnostics => document.diagnostics;

  /// [body]'s result, with what it leaves behind taken back: the schemas it
  /// reads are read again where they are needed, and what that warns of is
  /// warned of then.
  T speculate<T>(T Function() body) {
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

  /// What the schema at [node] admits, read in its own resource (an
  /// `$id`). Throws [GenerateError] where it, or a schema it reaches,
  /// reaches itself without an object or array in between
  /// ([References.check]), and where it is being read already: a property
  /// or item read while the schema it reaches is ([_readNow]).
  Info analyze(Node node) {
    final entered = document.enter(node);
    final key = cacheKey(entered);
    final cached = _cache[key];
    if (cached != null) return cached;
    _references.check(entered);
    final at = _stack.indexOf(entered.key);
    if (at >= 0) {
      throw cycleError(entered, [..._stack.sublist(at), entered.key]);
    }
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
  String cacheKey(Node node) => scopedKey(document, node);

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
    return unionInfo(_facetNode(facet), variants, true, null).copyWith(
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
    final any = unionInfo(
      at,
      variants,
      false,
      null,
      passes: variants.every((v) => !says(v.info)),
    );
    return meet(at, [item, any]).copyWith(
      meets:
          '${identity(item)} & any of '
          '${[for (final alt in alternatives) key(alt)].join(' | ')}',
    );
  }

  /// What [info] is the schema of, as a key.
  String identity(Info info) => switch (info) {
    Info(alias: final alias?) => cacheKey(alias),
    Info(meets: final meets?) => meets,
    _ => cacheKey(info.node),
  };

  /// What the `$dynamicRef` [ref] in the schema at [node] reaches, read in
  /// its own resource ([References.dynamicReach]).
  Node dynamicReach(Node node, String ref) =>
      _references.dynamicReach(document.enter(node), ref).node;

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

  // One schema read: its own keywords, its references, `allOf`, `oneOf` and
  // `anyOf` met, and then what its `if` / `then` / `else`, dependent keys
  // and `not` say of that.

  Info _read(Node node) {
    final m = node.map;
    if (m != null &&
        !_perPart.contains(cacheKey(node)) &&
        _evaluations.leftToConditional(node, m) &&
        speculate(() => _readPerPart(node) != null)) {
      final read = _readPerPart(node);
      if (read != null) return read;
    }
    return _readSchema(node)!;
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
    if (!_version.isJsonSchema) {
      // A 3.0 Schema Object is an object, whose `type` is a string.
      if (value is! Map<String, Object?>) {
        throw GenerateError(
          node.at,
          'a schema must be an object in OpenAPI 3.0',
        );
      }
      if (value['type'] case final type? when type is! String) {
        throw GenerateError(
          childAt(node, 'type'),
          'type must be a string in OpenAPI 3.0',
        );
      }
    }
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
      unread.addAll(_unreadOf(target.node));
      ignoredNots.addAll(_ignoredNotsOf(target.node));
      if (!_version.isJsonSchema) {
        // 3.0: everything next to $ref is ignored (a Reference Object's
        // other fields SHALL be ignored).
        var result = refInfo.copyWith(node: node, doc: null);
        if (looseNullable && m['nullable'] == true) result = addNull(result);
        return result;
      }
      parts.add(refInfo);
    } else if (ref != null) {
      throw GenerateError(childAt(node, r'$ref'), r'$ref must be a string');
    }
    final dynamicRef = m[r'$dynamicRef'];
    if (_version.isJsonSchema && dynamicRef is String) {
      final target = _references.dynamicReach(node, dynamicRef);
      parts.add(_reference(node, target));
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
                  ? _unionMembers.keys(
                      membersNode.child('$i'),
                      declared is Map<String, Object?> ? declared : null,
                    )
                  : null,
            ),
        ],
        exactlyOne,
      ));
    }
    for (final (variants, exactlyOne) in unions) {
      parts.add(
        unionInfo(
          node,
          exactlyOne ? _shared(variants) : variants,
          exactlyOne,
          _unionMembers.discriminator(node, m),
          // No member says its kinds: the others pass where it is met.
          passes: variants.every((v) => !says(v.info)),
        ),
      );
    }
    var met =
        _oneOfRest(node, m, [
          ...beforeUnions,
          if (unions.length == 2) parts.last,
        ]) ??
        meet(node, parts);
    // A union of one member is that member, as an allOf one is.
    for (final (variants, _) in unions) {
      if (variants.length == 1) {
        ignoredNots.addAll(_ignoredNotsOf(variants.single.member));
      }
    }
    final conditional = _conditionals.of(node, m);
    // else read for every value is what the schema says where none of its
    // values passes if.
    if (conditional != null &&
        conditional.everyValue &&
        _ifAdmitsNone(node, node, met)) {
      _diagnostics.retract(childAt(node, 'if'), elseForEveryValue);
    }
    final read = conditional == null
        ? null
        : _conditional(node, m, met, conditional);
    if (read != null) {
      met = read;
    } else if (_conditionals.asks(m)) {
      // Ignored alone where no Dart type says the values `if` does not
      // admit of what the schema admits ([_conditional]).
      if (conditional != null) {
        _diagnostics.warn(childAt(node, 'if'), conditionalIgnored);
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
    final rejected = m.containsKey('not') ? refuter.notValues(node) : null;
    if (rejected != null) result = _notValues(node, result, rejected);
    result = _readIgnoredNots(node, result, ignoredNots);
    if (!_version.isJsonSchema && looseNullable && m['nullable'] == true) {
      result = addNull(result);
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
    if (all.length > 1) return never(rest);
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
        !s.keys.every((k) => k == 'contains' || isAnnotation(k))) {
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

  // A schema's own keywords: everything but its references and its `allOf`,
  // `oneOf` and `anyOf`; its object and array facets.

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
    listed ??= fixedValues(node, m, kinds, _version);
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

    // The keywords of objects and of arrays the facets read. Without `type`
    // they make the value no kind: they ask only of values of theirs, and
    // a value of another kind passes them.
    final objectAsks = objectAsking(_version).any(m.containsKey);
    final arrayAsks = arrayAsking(_version).any(m.containsKey);
    if (objectAsks ||
        arrayAsks ||
        (_version.isJsonSchema && objectMemberKeywords.any(m.containsKey)) ||
        stringKeywords.any(m.containsKey) ||
        numberKeywords.any(m.containsKey)) {
      constraint = true;
    }

    final format = m['format'];
    final doubleFormat = format == 'float' || format == 'double';
    // 3.0 says bytes with `format: binary`; 3.1 says `format` has no effect
    // on how content is encoded, unless asked to read it as 3.0 does.
    var binary = format == 'binary' && (!_version.isJsonSchema || binaryFormat);
    // The bytes as they are: `contentEncoding: binary` (MIME's, in any
    // case), or binary content that no other encoding makes text.
    final contentMediaType = m['contentMediaType'];
    if (_version.isJsonSchema &&
        contentMediaType is String &&
        !isMediaType(contentMediaType)) {
      throw GenerateError(
        childAt(node, 'contentMediaType'),
        'not a media type',
      );
    }
    final contentEncoding = m['contentEncoding'];
    if (_version.isJsonSchema &&
        ((contentEncoding is String &&
                contentEncoding.toLowerCase() == 'binary') ||
            (contentMediaType is String &&
                !m.containsKey('contentEncoding') &&
                isBinaryMediaType(contentMediaType)))) {
      binary = true;
    }

    final object = objectAsks ? _objectFacet(node, m) : null;
    final array = arrayAsks ? _arrayFacet(node, m) : null;
    // Values another schema met with it lists pass these too.
    final admits = valueCheck(m, _version);
    // Where it admits no object, its other kinds are what it admits.
    if (object != null && noObject(object)) {
      kinds &= ~Kind.object;
      said = true;
    }

    var info = _counted(
      Info(
        node: node,
        kinds: kinds,
        said: said,
        typed: typed,
        literals: literals,
        object: object,
        array: array,
        doubleFormat: doubleFormat,
        binary: binary,
        doc: docOf(m, _version),
        readOnly: m['readOnly'] == true,
        writeOnly: m['writeOnly'] == true,
        constraint: constraint || doubleFormat || binary || admits != null,
        admits: admits,
      ),
    );
    if (m.containsKey('not')) info = _not(node, info);
    _conditionals.warn(node, m);
    return info;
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
          for (final (pattern, _) in patterns) patternMatches(pattern, name),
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
          if (patternMatches(pattern, key) == true) s,
      ]);
    }
    patterns.removeWhere((p) => fixedTexts(p.$1) != null);
    List<Node>? additional;
    var closed = false;
    // unevaluatedProperties is additionalProperties where nothing next to
    // it evaluates ([Evaluations.unevaluated]).
    final apKey = m.containsKey('additionalProperties')
        ? 'additionalProperties'
        : _evaluations.unevaluated(m, 'unevaluatedProperties') != null
        ? 'unevaluatedProperties'
        : null;
    // A value that is no schema admits every value, as `true` does.
    final ap = apKey == null ? null : m[apKey];
    if (ap == false) {
      if (patterns.isEmpty) closed = true;
    } else if (ap is Map<String, Object?> && !isEmptySchema(ap)) {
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
      final unread = asksOfRest(m['unevaluatedProperties'])
          ? _evaluations.unreadKeys(
              node,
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
    return keyless(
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
        names: asksOfNames(m['propertyNames'], _version)
            ? [node.child('propertyNames')]
            : const [],
      ),
    );
  }

  ArrayFacet _arrayFacet(Node node, Map<String, Object?> m) {
    final prefix = <List<Node>>[];
    var items = <Node>[];
    var closed = false;
    // unevaluatedItems is items where nothing else evaluates the rest.
    final itemsKey = m.containsKey('items') ? 'items' : 'unevaluatedItems';
    final it = itemsKey == 'items'
        ? m['items']
        : _evaluations.unevaluated(m, 'unevaluatedItems');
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
    // are met ([_evaluated]).
    List<Node>? unevaluated;
    var said = const <String>{};
    if (_version.isJsonSchema &&
        !m.containsKey('items') &&
        m.containsKey('unevaluatedItems') &&
        evaluatingItemKeywords.any(m.containsKey)) {
      final up = m['unevaluatedItems'];
      final asks =
          up == false || (up is Map<String, Object?> && !isEmptySchema(up));
      final unread = asks
          ? _evaluations.unreadItems(
              node,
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
      final ev = asks && unread == null
          ? _evaluations.itemsEvaluated(node, top: true)
          : null;
      final many = ev != null && !ev.rest && ev.manyCases;
      if (many) {
        _diagnostics.info(
          childAt(node, 'unevaluatedItems'),
          'unevaluatedItems is ignored: which items are left to it makes '
          'more than 1000 cases',
        );
      }
      final read = asks && unread == null && !many;
      unevaluated = read ? [node.child('unevaluatedItems')] : const [];
      if (read) said = _contains.unowedCounts(node);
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
    return _contains.facet(node, m, own);
  }

  // `oneOf`: the values two members admit left out.

  /// oneOf admits a value only one member admits, so a value a member lists
  /// (`enum`, `const`) and another lists or admits is in neither: it is
  /// left out of the members that list it. One that admits it by its kind
  /// (`string` for `"a"`) keeps it, as a Dart type cannot leave it out;
  /// `boolean` lists `true` and `false` where another member lists one of
  /// them, and a member whose one object is `{}` (closed to every key, or
  /// `maxProperties: 0`) lists it, a member of no object where that is left
  /// out. A member counts a value only where its keywords decide it admits
  /// it (`Refuter.acceptsAt`). `null` is left to `Lowering`, which counts
  /// the members admitting it the same way.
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
            emptyObjectOnly(v.info.object),
    ];
    if (empty.contains(true)) {
      for (var i = 0; i < variants.length; i++) {
        if (empty[i]) lists[i] = const [<String, Object?>{}];
      }
    }
    // A member counts a value only where its keywords say it admits it: its
    // type admits more where one of them is ignored (an `if`). One that
    // lists none counts those it admits by its keywords (`type: string`
    // for `"a"`).
    final twice = <Object?>[];
    for (final list in lists) {
      for (final value in list) {
        if (twice.any((w) => jsonEquals(w, value))) continue;
        var count = 0;
        for (var i = 0; i < lists.length; i++) {
          if ((lists[i].isEmpty || lists[i].any((w) => jsonEquals(w, value))) &&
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
                : leaving(variants[i].info, dropped),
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
          left = withoutNull(left);
        }
      }
      if (!left.isNever) kept.add(Variant(v.member, left, keys: v.keys));
    }
    return partsLeft(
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
    // The values of [v] no other admits: of each part, those the others
    // leave, set by set, where one set does not say what they leave.
    var parts = [v.info];
    for (final other in variants) {
      if (other.member.key == v.member.key) continue;
      final left = refuter.refuted(other.member, [node]);
      final sets = left == null
          ? refuter.refutedTerms(other.member, [node])
          : [left];
      if (sets == null) continue;
      parts = [
        for (final part in parts)
          for (final set in sets)
            if (restrict(part, set) ?? part case final kept when !kept.isNever)
              kept,
      ];
      if (parts.isEmpty) return true;
    }
    return false;
  }

  // `if` / `then` / `else` where a Dart type says it ([Conditionals.of]).

  /// [s], what the schema at [node] admits by its other keywords, with its
  /// `if` / `then` / `else` read as [read] says ([Conditionals.of]): where
  /// `if` admits the value, it meets `if` and `then`; where it does not, it
  /// meets `else`, of the values [Conditional.refuted] has: one part admits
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
    Conditional read,
  ) {
    final ifNode = node.child('if');
    final thenNode = m.containsKey('then') ? node.child('then') : null;
    final elseNode = m.containsKey('else') ? node.child('else') : null;
    final thenInfo = thenNode == null ? null : analyze(thenNode);
    final elseInfo = elseNode == null ? null : analyze(elseNode);
    final thenDoc = thenInfo?.doc ?? Doc.none;
    final elseDoc = elseInfo?.doc ?? Doc.none;
    var first = _withPartNots(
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
        : _withPartNots(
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
    final keepsFirst = !first.isNever || !says(first);
    final variants = [
      if (keepsFirst) Variant(thenNode ?? ifNode, first),
      if (!second.isNever || !says(second)) Variant(elseNode ?? ifNode, second),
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
    return unionInfo(
      node,
      variants,
      restricted != null,
      null,
      doc: s.doc,
      readOnly: s.readOnly,
      writeOnly: s.writeOnly,
      passes: variants.any((v) => !says(v.info)),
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

  // `if` / `then` / `else` that a schema ignores alone ([_unread]), read
  // where what the schema it is read in admits decides which part holds.

  /// What [_unread] keeps for the schema at [node], which is read.
  List<Node> _unreadOf(Node node) =>
      _unread[cacheKey(document.enter(node))] ?? const [];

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
          _diagnostics.retract(childAt(c, 'if'), conditionalIgnored);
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
      return partsLeft(node, met, regions, true, null);
    }

    final said = speculate(() {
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
        return _withPartNots(node, meet(node, [region, analyze(n)]), [n]);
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
      return _withPartNots(node, meet(node, [met, analyze(elseNode)]), [
        elseNode,
      ]).copyWith(doc: met.doc);
    }
    final refuted = refuter.refuted(ifNode, [c, node]);
    final always =
        admitted == true ||
        (refuted != null &&
            speculate(() {
              final rest = restrict(met, refuted);
              return rest != null && _admitsNone(rest);
            }));
    if (always) {
      // Of values if admits each of, it says nothing more.
      final read = [
        if (admitted != true) ifNode,
        if (m.containsKey('then')) c.child('then'),
      ];
      return _withPartNots(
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
  /// where they are lists of one list type ([listsMerge]), and as a union
  /// of a class each where they and [met] are objects alone
  /// ([objectsAlone]), documented by `then` and `else`. The part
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
        _withPartNots(node, meet(node, [met, ...parts.map(analyze)]), parts),
      );
      final otherwise = _evaluated(
        elseNode == null
            ? met
            : _withPartNots(node, meet(node, [met, analyze(elseNode)]), [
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
      final lists = listsMerge(first, second);
      if (!lists &&
          !(objectsAlone(met) && objectsAlone(first) && objectsAlone(second))) {
        return null;
      }
      // Objects are a class each, documented by then and else; lists one
      // list. Values of other kinds pass parts that do not say their kinds.
      return (
        unionInfo(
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
          passes: !says(first) || !says(second),
        ),
        unsaid,
      );
    }

    final said = speculate(() {
      final before = {..._diagnostics.warnings};
      final parts = read();
      return parts != null && _diagnostics.warnings.every(before.contains);
    });
    if (!said) return null;
    final (info, unsaid) = read()!;
    if (unsaid) _diagnostics.warn(childAt(c, 'if'), elseForEveryValue);
    return info.copyWith(doc: met.doc);
  }

  /// Whether the `if` of the schema at [c] admits none of the values [part]
  /// has: as [_ifAdmitsNone] says, or [part] is the empty array alone and
  /// `if` admits no empty array ([_rejectsEmpty]).
  bool _ifAdmitsNoneOf(Node node, Node c, Info part) =>
      _ifAdmitsNone(node, c, part) ||
      (part.union == null &&
          part.effectiveKinds == Kind.array &&
          emptyArrayOnly(part.array) &&
          _rejectsEmpty(c.child('if')));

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

    final said = speculate(() {
      final before = {..._diagnostics.warnings};
      final shape = read();
      return shape != null && _diagnostics.warnings.every(before.contains);
    });
    if (!said) return null;
    return read()?.copyWith(doc: met.doc);
  }

  /// [a] and [b], the parts of an `if` / `then` / `else`, as one shape where
  /// they differ in the value of [key] alone ([alikeBut]), [b] objects only
  /// and each admitting some: the value of [key] is one of those of each, in
  /// their order, and the key is required where both require it. `null`
  /// where they differ otherwise.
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
        !alikeBut(x, y, key)) {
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

  /// Whether the `then` and `else` of the schema at [c] (that at [node], or
  /// one its `allOf` lists in it) add nothing a Dart type says to [met],
  /// what the schema at [node] admits: they say only what no Dart type says
  /// ([boundsOnly]), and they leave the kinds and the values listed of the
  /// value and of the properties they bound as they are, `then` in the
  /// values `if` admits and `else` in those it does not ([refuted]) or,
  /// where no Dart type says those, in every value [met] has: a kind or a
  /// value of a property that only values `if` does not admit have is in
  /// each. Read without keeping what it reads.
  bool _addsNothingSaid(Node node, Node c, Info met, ValueSet? refuted) {
    final m = c.map!;
    bool unchanged(Info region, Node part) {
      final keys = boundsOnly(
        part,
        region.effectiveKinds,
        (k) => _neverHas(region, k),
      );
      if (keys == null) return false;
      final narrowed = meet(node, [region, analyze(part)]);
      // A union's members are not compared key by key: not told.
      if (region.union != null || !sameSaid(region, narrowed)) return false;
      // Properties bound no value of another kind.
      if (region.effectiveKinds & Kind.object == 0) return true;
      for (final key in keys) {
        final before = _valueAt(region.object, key, part);
        final after = _valueAt(narrowed.object, key, part);
        if (before == null || after == null || !sameSaid(before, after)) {
          return false;
        }
      }
      return true;
    }

    return speculate(() {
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

  /// Whether the `if` of the schema at [c] (that at [node], or one its
  /// `allOf` lists in it) admits none of the values [met], what the schema
  /// at [node] admits, has. Values of the kinds the keywords of `if` say
  /// nothing of pass it; of the others, those it and the schema admit
  /// together, which it reads without keeping what it reads.
  bool _ifAdmitsNone(Node node, Node c, Info met) {
    final ifNode = c.child('if');
    return met.effectiveKinds & ~Kind.object & refuter.kindsAtMost(ifNode) ==
            0 &&
        speculate(() => _admitsNone(meet(node, [met, analyze(ifNode)])));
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

  // `not`: the values it leaves where a Dart type says them, the values it
  // lists left out, and the `not` a schema ignores alone ([_ignoredNots])
  // applied where it is read with more.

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
    final values = refuter.notValues(c);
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
    for (final (_, at) in refuter.notValues(c) ?? const <(Object?, Node)>[]) {
      retract(at.at, _notIgnoredForValue);
    }
  }

  /// [part], a part of the `if` / `then` / `else` of a schema met with
  /// what the schema at [node] admits, with the nots [read] (the `if` and
  /// `then` it meets, or the `else`) ignore alone, which [part] may say
  /// ([_readIgnoredNots]).
  Info _withPartNots(Node node, Info part, List<Node> read) {
    for (final c in [for (final r in read) ..._ignoredNotsOf(r)]) {
      final applied = _applyNot(node, part, c);
      if (applied == null) continue;
      part = applied;
      if (_within(c, node)) _retractNot(c);
    }
    return part;
  }

  /// [info] with only the values its `not` leaves (`Refuter.refuted`), where
  /// a Dart type says them: of other kinds, objects without a key, arrays of
  /// other lengths, values of a list. The values `enum` / `const` list are
  /// left out of the whole schema ([_notValues]). Any other `not` is
  /// ignored, with a warning.
  Info _not(Node node, Info info) {
    final notNode = node.child('not');
    final left = refuter.refuted(notNode, [node]);
    if (left != null) {
      final restricted = restrict(info, left);
      if (restricted != null) return restricted.copyWith(constraint: true);
    }
    if (refuter.notValues(node) != null) return info;
    _notIgnored(node);
    _warnNot(notNode);
    return info;
  }

  /// [info], the schema at [node], without the values its `not` lists
  /// ([rejected], each with where it is: [Refuter.notValues]): left out of
  /// the values it lists, of each member of a union. Where there is no
  /// list, Dart leaves out null, the booleans (`boolean` without `true` is
  /// `false`) and the empty string where its `maxLength: 0` leaves no other
  /// alone, or that of the schema it is read [within]; the other values its
  /// kinds admit stay: with a warning on each where one is left out, else
  /// on the whole `not`. One no kind admits asks nothing.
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
      return unionInfo(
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
    // Of other kinds too (a schema of booleans alone lists both).
    return unionInfo(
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

  // `unevaluatedProperties` and `unevaluatedItems` once a schema's parts are
  // met.

  /// [info], the schema its parts met make, as the schemas it is met with
  /// see it: its `unevaluatedProperties` types the keys none of them
  /// evaluates (`ObjectFacet.evaluatedBy`) and its `unevaluatedItems` the
  /// items ([Contains.evaluated]), in each member of a union; one that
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
      if (!union.exactlyOne) kept = alikeArrays(kept);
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
      return unionInfo(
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
        info.copyWith(array: _contains.evaluated(array), meets: info.meets),
      );
    }
    final object = info.object;
    final unevaluated = object?.unevaluated;
    if (object == null || unevaluated == null) return info;
    final evaluated = object.evaluatedBy(unevaluated);
    if (!noObject(evaluated)) {
      return info.copyWith(object: evaluated, meets: info.meets);
    }
    return info.copyWith(
      kinds: info.kinds & ~Kind.object,
      said: true,
      object: evaluated,
      meets: info.meets,
    );
  }

  // `dependentRequired` and `dependentSchemas` (design: キーの依存).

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
    if (identical(result, info) || !noObject(object)) return result;
    return result.copyWith(
      kinds: result.kinds & ~Kind.object,
      said: true,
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
    final cased = unionInfo(node, variants, false, null, passes: true);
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
    return partsLeft(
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
  /// only what no Dart type says or what none has ([boundsOnly]).
  bool _asksNothingOf(Info info, String key, Node at) =>
      _neverHas(info, key) ||
      boundsOnly(at, Kind.object, (k) => _neverHas(info, k)) != null;

  // Schemas met: one schema admitting what all of them admit ([meet]), and
  // whether one adds anything to another ([_adds]).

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
        if (!identical(q, p)) result = withHolders(result, q.array);
      }
      if (p.admitsNull && constraining.any(rejectsNull)) {
        return withoutNull(result);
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
        if (asksOfRest(s.value)) s,
    ];
    if (asking.isNotEmpty &&
        unions.any(
          (u) => !u.union!.exactlyOne && evaluateApart(u.union!.variants),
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
    // Of an array several members of an anyOf admit, the items the
    // contains of each match are evaluated, for the unevaluatedItems beside
    // them.
    final items = base?.array?.unevaluated;
    final spread = items != null && items.isNotEmpty;
    List<Variant> passed(Info u) {
      final union = u.union!;
      var variants = union.variants;
      if (spread && !union.exactlyOne) variants = spreadHolders(variants);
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
          ? withHolders(v.info, base?.array)
          : meet(v.member, first ? [v.info, base] : [base, v.info]);
      if (base != null && info.admitsNull && rejectsNull(base)) {
        info = withoutNull(info);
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
    return unionInfo(
      node,
      met,
      unions.every((u) => u.union!.exactlyOne),
      unions.first.union!.discriminator,
      doc: doc,
      readOnly: readOnly,
      writeOnly: writeOnly,
      passes: constraining.every((p) => !says(p)),
    ).copyWith(refs: refs);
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
      if (ba.maxItems != null && ta.unsaid.any(_contains.once)) return true;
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
    if (object != null && noObject(object)) {
      kinds &= ~Kind.object;
      said = true;
    }
    return _counted(
      Info(
        node: node,
        kinds: kinds,
        said: said,
        typed: typed,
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
            o.patterns.any((p) => patternMatches(p.$1, key) != false)) {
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
    return keyless(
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
    // unsaid is said in the closed tuple they make met (see
    // [Contains.facet]).
    final matchless = a.matchless || b.matchless;
    final tuple =
        !matchless &&
        (closed || maxItems != null) &&
        !(maxItems != null && maxItems < (minItems ?? 0)) &&
        !(closed && (minItems ?? 0) > prefix.length);
    if (tuple) {
      contains = [...contains, ...unsaid.where(_contains.once)];
      unsaid = [...unsaid.where((c) => !_contains.once(c))];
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

  // A schema kept to the values of a [ValueSet] ([restrict]), and whether it
  // may admit a value.

  /// [info] with only the values [set] has; `null` where no Dart type says
  /// that: the numbers but the integers, values listed beside every value
  /// of another kind but `null` (the one value of its kind, which is listed
  /// with them), objects by keys in a union of them.
  Info? restrict(Info info, ValueSet set) {
    if (set.isAll) return info;
    if (set.isEmpty || info.isNever) return never(info);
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
      return partsLeft(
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
          !noObject(object)) {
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

/// Whether the schema at [c] is the schema at [node] or in it: not one a
/// reference reaches, whose own type is another.
bool _within(Node c, Node node) =>
    c.key == node.key || c.key.startsWith('${node.key}/');

const _notIgnoredMessage =
    'not is ignored: Dart has no type for what it leaves out';

const _notIgnoredForValue =
    'not is ignored for this value: Dart has no type that leaves it out';
