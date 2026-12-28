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
/// the members of unions (`union_members.dart`), object facets
/// (`object_facets.dart`), keywords (`keywords.dart`) and the values two
/// members of a `oneOf` admit (`one_of.dart`); what is kept of what a schema
/// ignores is in `ignored.dart`, what [Info]s become without reading a schema
/// is in `infos.dart`, and what facets say read from them alone beside them,
/// in `semantics/`.
library;

import '../diagnostics.dart';
import '../loader/document.dart';
import 'analyzer/conditionals.dart';
import 'analyzer/contains.dart';
import 'analyzer/evaluations.dart';
import 'analyzer/ignored.dart';
import 'analyzer/infos.dart';
import 'analyzer/keywords.dart';
import 'analyzer/object_facets.dart';
import 'analyzer/one_of.dart';
import 'analyzer/references.dart';
import 'analyzer/union_members.dart';
import 'keyword_sets.dart';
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
  required final bool binaryFormat,
}) {
  /// What schemas do not admit, as their keywords say it.
  late final Refuter refuter = Refuter(document, looseNullable: looseNullable);

  Acceptance get _acceptance => refuter.acceptance;

  Listing get _listing => refuter.listing;

  late final References _references = References(document);

  late final Conditionals _conditionals = Conditionals(refuter);

  late final Evaluations _evaluations = Evaluations(document, _conditionals);

  /// What `contains` says of arrays.
  late final Contains contains = Contains(refuter, _evaluations);

  late final UnionMembers _unionMembers = UnionMembers(document, _references);

  final Map<String, Info> _cache = {};

  /// The schemas being read ([analyze]), each for the one before it.
  final List<Node> _reading = [];

  /// The schemas whose `not` or `if` is being applied ([_apply]), in the
  /// schema being read.
  List<Node> _applying = const [];

  /// The schemas a `$ref` reaches by a JSON Pointer, by node key: the
  /// pointer's last token names one in no named schema (`Lowering`).
  final Set<String> pointedAt = {};

  /// The schemas being read with the `if` / `then` / `else` that decides
  /// what is left to their `unevaluatedProperties` / `unevaluatedItems` read
  /// part by part ([_readPerPart]), by key ([cacheKey]).
  final Set<String> _perPart = {};

  /// What reading each schema ignores, by its key ([cacheKey]).
  final Map<String, Ignored> _ignored = {};

  /// How many other `if` / `then` / `else` of the schema being read are not
  /// read yet: what they evaluate is not known.
  int _waiting = 0;

  /// The nots and `if`s a type ignores ([settleIgnored]), by their keys
  /// ([Ignored]).
  final Set<String> _ignoredKept = {};

  /// The warnings [_settleIgnored] took back, by the same keys.
  final Map<String, List<Diagnostic>> _takenBack = {};

  /// The pairs [_adds] is comparing.
  final Set<String> _comparing = {};

  /// The pairs the outermost [_addsInside] under way has compared, or is
  /// comparing.
  Set<String>? _compared;

  /// What [_meetNowhere] is meeting.
  final Set<String> _meeting = {};

  /// While [speculate] runs: how to take back what [analyze] and [_ignore]
  /// keep, in order.
  List<void Function()>? _undo;

  /// What [analyze] read last in [speculate], by key ([cacheKey]): taken
  /// back, a schema is not read again where it is needed again in the same
  /// place ([_place]), but what reading it changed is made again.
  final Map<String, _Reading> _readings = {};

  OasVersion get _version => document.version;

  Diagnostics get _diagnostics => document.diagnostics;

  /// [body]'s result, with what it leaves behind taken back: what reading a
  /// schema warns of is warned of where the schema is needed again
  /// ([_readings]).
  T speculate<T>(T Function() body) => _undone(body, (_) => false);

  /// [body]'s result, with what it leaves behind taken back where that is
  /// `null`.
  T? _attempt<T extends Object>(T? Function() body) =>
      _undone(body, (result) => result != null);

  T _undone<T>(T Function() body, bool Function(T result) keepIf) {
    final outer = _undo;
    final undo = _undo = [];
    var keep = false;
    try {
      return _diagnostics.undone(
        body,
        keepIf: (result) => keep = keepIf(result),
      );
    } finally {
      _undo = outer;
      if (keep) {
        outer?.addAll(undo);
      } else {
        for (final u in undo.reversed) {
          u();
        }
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
    final known = _readings[key];
    if (cached != null) {
      if (known != null) _reached(key, known);
      return cached;
    }
    final made = _diagnostics.made;
    final place = known == null && made == null ? '' : _place;
    if (known != null && known.place == place) {
      _again(key, known);
      _reached(key, known);
      return known.info;
    }
    _references.check(entered);
    final at = _reading.indexWhere((n) => n.key == entered.key);
    if (at >= 0) {
      throw cycleError(entered, [
        for (final n in _reading.sublist(at)) n.key,
        entered.key,
      ]);
    }
    final before = made?.length ?? 0;
    _reading.add(entered);
    // What a schema admits is not of where it is read.
    final applying = _applying;
    _applying = const [];
    try {
      final info = _listsAdmitted(_read(entered), [entered]);
      for (final MapEntry(key: ignored, value: c) in {
        if (listedBy(info).isNotEmpty)
          ..._ignoredWith(entered)
        else ...{
          for (final c in _ignoredBy(entered).nots) 'not ${c.key}': c,
          ..._ifsIgnoredBy(entered),
        },
      }.entries) {
        if (_decidesEach(ignored, c, info)) _unwarn(ignored, c, [entered]);
      }
      _unwarnUnevaluated(entered, info);
      _keep(key, info);
      if (made == null) {
        _readings.remove(key);
      } else {
        final own = made.sublist(before);
        made.length = before;
        _reached(key, _readings[key] = _Reading(info, own, place));
      }
      return info;
    } finally {
      _applying = applying;
      _reading.removeLast();
    }
  }

  /// Takes back the warnings of the `unevaluatedProperties` and
  /// `unevaluatedItems` that the type of the schema at [node], which admits
  /// [info], ignores, where it lists values and what they leave of each is
  /// decided ([Acceptance.acceptsAt]).
  void _unwarnUnevaluated(Node node, Info info) {
    bool decided(Info info) =>
        info.union?.variants.every((v) => decided(v.info)) ??
        info.literals?.every((v) => _acceptance.acceptsAt(node, v) != null) ??
        false;
    final ignored = [
      for (final d in _diagnostics.warnings)
        if (d.message.startsWith('unevaluated')) d,
    ];
    if (ignored.isEmpty || !decided(info)) return;
    for (final d in ignored) {
      _diagnostics.retract(
        d.at,
        d.message,
        (by) => by.scopedKey == node.scopedKey,
      );
    }
  }

  /// The nots and `if`s the schema at [node], which is read and lists its
  /// values, and those it is read with and the members of their unions
  /// ignore, by their keys ([Ignored]).
  Map<String, Node> _ignoredWith(Node node) => {
    for (final c in _ignoredBy(node).nots) 'not ${c.key}': c,
    ..._ifsIgnoredBy(node),
    for (final part in [
      ..._readWith(node),
      if (!_refAlone(node)) ...[
        ..._members(node, 'oneOf'),
        ..._members(node, 'anyOf'),
      ],
    ])
      ..._ignoredWith(document.enter(part)),
  };

  /// Whether the schema at [node] is its `$ref` alone, as 3.0 reads one:
  /// what is beside it says nothing.
  bool _refAlone(Node node) =>
      !document.version.isJsonSchema && node.member(r'$ref') != null;

  /// The members of the list of schemas [key] of the schema at [node].
  static List<Node> _members(Node node, String key) => [
    if (node.map?[key] case final List<Object?> members)
      for (var i = 0; i < members.length; i++) node.child(key).child('$i'),
  ];

  /// Whether the schema at [from] reaches the one at [to] ([References]).
  bool reaches(Node from, Node to) => _references.reaches(from, to);

  /// Whether the schema at [node] reaches itself ([References]).
  bool reachesItself(Node node) => _references.reachesItself(node);

  /// The schemas that are [declared] which the one at [node] is, refers to
  /// or holds ([References.declaredIn]). Reads none of them, so that nothing
  /// is warned of.
  List<Node> declaredIn(Node node, bool Function(Node node) declared) =>
      _references.declaredIn(node, declared);

  /// [info], what the schemas at [nodes] admit met, without the values it
  /// lists that one of them rejects, where its keywords decide that
  /// ([Acceptance.acceptsAt]): what only some of its members list, or what
  /// two members of a `oneOf` admit, is told of each value once all is met.
  Info _listsAdmitted(Info info, List<Node> nodes) {
    bool rejected(Object? value) =>
        nodes.any((n) => _acceptance.acceptsAt(n, value) == false);
    if (!listedBy(info).any(rejected)) return info;
    return leaving(rejected(null) ? withoutNull(info) : info, rejected);
  }

  /// Where a schema is read: the schemas being read, which it cannot read, and
  /// what is being compared and met. What was read before it can matter too,
  /// where schemas refer to each other; that is not told apart.
  String get _place =>
      [for (final n in _reading) n.key, ..._comparing, ..._meeting].join('\n');

  void _keep(String key, Info info) {
    _cache[key] = info;
    _undo?.add(() => _cache.remove(key));
  }

  /// Makes what reading [key] changed again, where it is taken back.
  void _again(String key, _Reading reading) {
    if (_cache.containsKey(key)) return;
    final outer = _diagnostics.made;
    _diagnostics.made = null;
    for (final change in reading.made) {
      change();
    }
    _diagnostics.made = outer;
    _keep(key, reading.info);
  }

  /// Keeps that what is being read needs [key], read as [reading].
  void _reached(String key, _Reading reading) =>
      _diagnostics.made?.add(() => _again(key, reading));

  /// What reading the schema at [node] ignores ([_ignored]).
  Ignored _ignoredBy(Node node) =>
      _ignored[cacheKey(document.enter(node))] ?? const Ignored();

  /// Keeps what the schema at [node], being read, ignores: what it did, with
  /// [change] made of it; and how to do so again with what is being read.
  /// [undo] takes back what [change] changed, and that alone, of what is
  /// ignored now, given what was before.
  void _ignore(
    Node node,
    Ignored Function(Ignored ignored) change, {
    required Ignored Function(Ignored ignored, Ignored before) undo,
  }) {
    final key = cacheKey(node);
    void keep() {
      final before = _ignored[key] ?? const Ignored();
      _ignored[key] = change(before);
      _undo?.add(() => _ignored[key] = undo(_ignored[key]!, before));
    }

    _diagnostics.made?.add(keep);
    keep();
  }

  /// The key [analyze] keeps what [node] admits by: its location, and the
  /// dynamic scope it is read in where a `$dynamicRef` can read that.
  String cacheKey(Node node) => document.scopedKey(node);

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
      info = left.copyWith(
        meets: madeOf([info], (of) => '${of.single} within ${at.at}'),
      );
    }
    return info;
  }

  /// The value of a property of [parts] ([facet]'s): one of theirs.
  Info _oneOfParts(PropertyFacet facet, List<PropertyFacet> parts) {
    final variants = [
      for (final p in parts) Variant(_facetNode(p), propertyInfo(p)),
    ];
    return unionInfo(_facetNode(facet), variants, true, null).copyWith(
      meets: madeOf([
        for (final v in variants) v.info,
      ], (of) => 'one of ${of.join(' | ')}'),
    );
  }

  /// Where the property [facet] says is: its first schema, else where its
  /// value is restricted. (A facet of parts has the schemas of its first,
  /// which has the schema of the `if` that tells them apart.)
  static Node _facetNode(PropertyFacet facet) =>
      facet.schemas.isNotEmpty ? facet.schemas.first : facet.within.first.$2;

  /// The schemas of one property or item, met. A meet of several is known
  /// by what it meets ([Info.meets]), each once: the same wherever they are
  /// met.
  Info meetNodes(Node at, List<Node> schemas) {
    if (schemas.isEmpty) return Info(node: at);
    // One met with itself is that schema.
    final parts = {
      for (final s in schemas) cacheKey(document.enter(s)): analyze(s),
    };
    if (parts.length == 1) return parts.values.single;
    final whole = meet(at, [...parts.values]);
    final met = _withIgnored(schemas, whole, (c, applied) {});
    if (met.alias != null || (identical(met, whole) && met.meets != null)) {
      return met;
    }
    final keys = {
      for (final MapEntry(:key, value: part) in parts.entries)
        switch (part) {
          Info(alias: final alias?, meets: null) => cacheKey(alias),
          _ => key,
        },
    };
    return met.copyWith(
      meets: Meets((keys.toList()..sort()).join(' & '), keys.join(' & ')),
    );
  }

  /// [met], what [schemas] admit met, with what they ignore alone: the nots
  /// ([Ignored.nots]) where a Dart type says them of it ([_applyNot]), of
  /// each of which [each] is told whether it is, and without the values it
  /// lists that one of [schemas] rejects ([_listsAdmitted]).
  Info _withIgnored(
    List<Node> schemas,
    Info met,
    void Function(Node c, bool applied) each,
  ) {
    for (final c in {
      for (final s in schemas)
        for (final c in _ignoredBy(s).nots) c.key: c,
    }.values) {
      final applied = _applyNot(schemas, met, c);
      each(c, applied != null || _decidesEach('not ${c.key}', c, met));
      met = applied ?? met;
    }
    return _listsAdmitted(met, schemas);
  }

  /// Settles the warnings of the nots and the `if`s that [schemas], of a
  /// value of the type of the schema at [node] (a property, an item or the
  /// value of another key), ignore alone: one in [node] is not ignored where
  /// each type with it applies it ([meetNodes]), whichever is made first. An
  /// `if` is applied where it is decided for each value listed.
  void settleIgnored(Node node, List<Node> schemas) {
    final parts = [for (final s in schemas) analyze(s)];
    final nots = [for (final s in schemas) ..._ignoredBy(s).nots];
    final partly = {for (final s in schemas) ..._ifsIgnoredBy(s)};
    if (nots.isEmpty && partly.isEmpty) return;
    // That schema's own type.
    if (parts.length == 1) {
      for (final c in nots) {
        _settleIgnored('not ${c.key}', c, schemas, applied: false);
      }
      for (final MapEntry(:key, value: c) in partly.entries) {
        _settleIgnored(key, c, schemas, applied: false);
      }
      return;
    }
    final entered = [for (final s in schemas) document.enter(s)];
    final met = meet(node, parts);
    _withIgnored(schemas, met, (c, applied) {
      _settleIgnored('not ${c.key}', c, entered, applied: applied);
    });
    for (final MapEntry(:key, value: c) in partly.entries) {
      _settleIgnored(key, c, entered, applied: _decidesEach(key, c, met));
    }
  }

  /// Settles the warnings of what the `propertyNames` at [names], of objects
  /// that have no key but [keys] (any, where that is `null`), ignores: it is
  /// no type, and applied where each key is decided.
  void settleNames(Node names, Iterable<String>? keys) {
    analyze(names);
    final node = document.enter(names);
    for (final MapEntry(:key, value: c) in _ignoredWith(node).entries) {
      _settleIgnored(
        key,
        c,
        [node],
        applied:
            keys != null &&
            keys.every((k) => _acceptance.acceptsAt(c, k) != null),
      );
    }
  }

  /// Whether the `not` or `if` of the schema at [c], known by [key]
  /// ([Ignored]), is decided for each value of [info]: each that is listed
  /// (and `null` alone) by the keywords there ([Acceptance.acceptsAt]), those
  /// of other kinds as it asks nothing of them. What the schema ignores alone
  /// is applied then ([_listsAdmitted]).
  bool _decidesEach(String key, Node c, Info info) {
    if (info.union case final union?) {
      return union.variants.every((v) => _decidesEach(key, c, v.info));
    }
    final kinds = info.effectiveKinds;
    final listed =
        info.literals ?? (kinds & ~Kind.nul == 0 ? const [null] : null);
    if (listed != null) {
      return listed.every((v) => _acceptance.acceptsAt(c, v) != null);
    }
    final asked = key.startsWith('not ') ? 'not' : 'if';
    return (asked == 'not' || !c.map!.containsKey('else')) &&
        kinds & _listing.kindsAtMost(c.child(asked)) == 0;
  }

  /// What a schema made of [infos] is known by: [key] of what each is.
  Meets madeOf(List<Info> infos, String Function(List<String> of) key) => Meets(
    key([for (final i in infos) identity(i)]),
    key([for (final i in infos) identity(i, inOrder: true)]),
  );

  /// [item], the item at [index] of [array], [at]'s, or one past its prefix
  /// where that is `null`, matching one at least of each of the
  /// [ArrayFacet.anyOf] that bound it.
  Info anyOfItem(Node at, ArrayFacet array, Info item, int? index) {
    for (final any in array.anyOf) {
      if (index != null && index < any.from) continue;
      item = _anyOf(at, item, any.alternatives);
    }
    return item;
  }

  /// An item of [item], [at]'s, that matches one of [alternatives] (each
  /// the schemas it meets) at least (see [ItemsAnyOf]). Known by what it
  /// meets ([Info.meets]), the same wherever it is.
  Info _anyOf(Node at, Info item, List<List<Node>> alternatives) {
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
      meets: madeOf(
        [item],
        (of) =>
            '${of.single} & any of '
            '${[for (final alt in alternatives) key(alt)].join(' | ')}',
      ),
    );
  }

  /// What [info] is the schema of, as a key: that of several schemas met is
  /// the same in whatever order they are, but where [inOrder].
  String identity(Info info, {bool inOrder = false}) => switch (info) {
    Info(meets: final meets?) => inOrder ? meets.inOrder : meets.key,
    Info(alias: final alias?) => cacheKey(alias),
    _ => cacheKey(info.node),
  };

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
    return _readWhole(node) ?? _readSchema(node)!;
  }

  /// What the schema at [node] admits, with each `if` / `then` / `else` that
  /// the schemas read with it (its `$ref` target, its `allOf` members) read
  /// alone and only in part ([Ignored.partly]) read with all [node] admits
  /// instead: `null` where there is none, and where that leaves as much of
  /// them ignored, but of those in [node] itself, which are its own to read.
  Info? _readWhole(Node node) {
    if (!_version.isJsonSchema) return null;
    final alone = <String, Node>{};
    for (final part in _readWith(node)) {
      analyze(part);
      alone.addAll(_partlyOf(part));
    }
    if (alone.isEmpty) return null;
    return _attempt(() {
      final info = _readSchema(node, whole: true);
      if (info == null) return null;
      final still = _ignoredBy(node).partly;
      final left = alone.keys.where(still.containsKey).length;
      if (left == alone.length &&
          !alone.values.every((n) => _within(n, node))) {
        return null;
      }
      _unsay(node, alone, still);
      return info;
    });
  }

  /// Takes back the warnings of those of [alone] of the schema at [node]
  /// that are not among [still]: no value it admits is left to them.
  void _unsay(Node node, Map<String, Node> alone, Map<String, Node> still) {
    for (final MapEntry(:key, value: c) in alone.entries) {
      if (!still.containsKey(key)) _unwarn(key, c, [node]);
    }
  }

  /// The warnings of the `not` or `if` of the schema at [c], which is read,
  /// known by [key] ([Ignored]).
  List<Diagnostic> _warnings(String key, Node c) => key.startsWith('not ')
      ? _ignoredBy(c).ownNot
      : [
          Diagnostic(
            childAt(c, 'if'),
            key.startsWith('else ') ? elseForEveryValue : conditionalIgnored,
          ),
        ];

  /// Warns that the type of the schema at [node] ignores the `not` or `if` of
  /// the schema at [c], known by [key] ([Ignored]), wherever that is.
  void _stillIgnored(String key, Node c, Node node) {
    for (final d in _warnings(key, c)) {
      _diagnostics.warn(d.at, d.message, by: node);
    }
  }

  /// Takes back the warnings of the `not` or `if` of the schema at [c], known
  /// by [key] ([Ignored]), of the schemas at [nodes] and those in them, which
  /// read it: a schema elsewhere that ignores it, as a reference's target or
  /// one that refers to it, has a type of its own.
  void _unwarn(String key, Node c, List<Node> nodes) {
    for (final d in _warnings(key, c)) {
      _diagnostics.retract(
        d.at,
        d.message,
        (by) => nodes.any((n) => _readIn(by, n)),
      );
    }
  }

  /// Whether the schema at [c] is the schema at [node] or in it, as read in
  /// the dynamic scope [node] is: in another it has a type of its own.
  bool _readIn(Node c, Node node) =>
      _within(c, node) &&
      cacheKey(Node(c.file, c.pointer, c.value, c.base, node.scope)) ==
          cacheKey(c);

  /// The schemas the one at [node] is read with: the target of its `$ref`,
  /// and its `allOf` members.
  List<Node> _readWith(Node node) => [
    for (final target in document.targets(node)) target.node,
    if (!_refAlone(node))
      for (final member in _members(node, 'allOf')) document.enter(member),
  ];

  /// The `if`s the schema at [node], which is read, ignores, and what those
  /// it reads leave ignored, by their keys ([Ignored]).
  Map<String, Node> _ifsIgnoredBy(Node node) => {
    for (final c in _ignoredBy(node).ifs) c.key: c,
    ..._partlyOf(node),
  };

  /// What the schema at [node], which is read, reads only in part
  /// ([Ignored.partly]), that one it is read with may read.
  Map<String, Node> _partlyOf(Node node) =>
      _leavesRest(document.enter(node)) ? const {} : _ignoredBy(node).partly;

  /// Whether the schema at [node] says of what its keywords leave: it reads
  /// its `if` / `then` / `else` itself, as what that evaluates is not left.
  bool _leavesRest(Node node) {
    final m = document.enter(node).map ?? const <String, Object?>{};
    return m.containsKey('unevaluatedProperties') ||
        m.containsKey('unevaluatedItems');
  }

  /// What the schema at [part], which [_readWhole] reads another with, admits
  /// but for the `if` / `then` / `else` it reads alone, which are added to
  /// [unread]. What reading it again warns of was, where it was read.
  Info _readLeaving(Node part, List<Node> unread, {bool every = false}) =>
      speculate(
        () => _readSchema(
          document.enter(part),
          whole: true,
          leaving: unread,
          every: every,
        )!,
      );

  /// What the schema at [node] admits, with the `if` / `then` / `else` that
  /// decides what is left to its `unevaluatedProperties` /
  /// `unevaluatedItems` read part by part, each part with what it
  /// evaluates: `null` where they are not read so ([_decided]).
  Info? _readPerPart(Node node) {
    final key = cacheKey(node);
    _perPart.add(key);
    try {
      return _readSchema(node);
    } finally {
      _perPart.remove(key);
    }
  }

  /// The members of the union that [key] of the schema at [node], [m], lists.
  List<Variant> _membersOf(Node node, Map<String, Object?> m, String key) {
    final members = node.child(key);
    final declared = m['properties'];
    return [
      for (var i = 0; i < (m[key]! as List<Object?>).length; i++)
        Variant(
          members.child('$i'),
          analyze(members.child('$i')),
          keys: key == 'oneOf'
              ? _unionMembers.keys(
                  members.child('$i'),
                  declared is Map<String, Object?> ? declared : null,
                )
              : null,
        ),
    ];
  }

  /// The members of the `oneOf` of the schema at [node], without the listed
  /// values that two of them admit.
  List<Variant> oneOfMembers(Node node) =>
      _withoutShared(_membersOf(node, node.map!, 'oneOf'));

  List<Variant> _withoutShared(List<Variant> members) => withoutShared(
    _acceptance,
    members,
    leaveOut: (info, values) => _leaveOut(info, values, {}, {}),
  );

  /// What the schema at [node] admits; read part by part ([_perPart]),
  /// `null` where the `if` / `then` / `else` is not read so. Where [whole],
  /// the `if`s that the schemas it is read with read only in part are read
  /// here ([_readWhole]): `null` where one is not. Where [leaving] is given,
  /// they, and those ignored alone, are added to it, not read; [every] `if`
  /// there is, where that is.
  Info? _readSchema(
    Node node, {
    bool whole = false,
    List<Node>? leaving,
    bool every = false,
  }) {
    final value = node.value;
    if (!_version.isJsonSchema) {
      // A 3.0 Schema Object is an object, whose `type` is a string; what is
      // next to a `$ref` is ignored.
      if (value is! Map<String, Object?>) {
        throw GenerateError(
          node.at,
          'a schema must be an object in OpenAPI 3.0',
        );
      }
      if (value['type'] case final type?
          when type is! String && value[r'$ref'] is! String) {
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
    // Those they read in part, where they are read here, and what they leave
    // ignored where not.
    final again = <Node>[];
    final alone = <String>{};
    final partly = <String, Node>{};
    // Read part by part, the one if / then / else is read here, whichever
    // schema has it; what reading it alone left ignored.
    final perPart = _perPart.contains(cacheKey(node));
    final apart = <String, Node>{};
    // What the schema at [part] admits, its [info], read already.
    Info readWith(Node part, Info info) {
      final ignored = _ignoredBy(part);
      ignoredNots.addAll(ignored.nots);
      final left = _partlyOf(part);
      if ((perPart || every) && !_leavesRest(part)) {
        final ifs = <Node>[];
        final rest = _readLeaving(part, ifs, every: true);
        if (ifs.isEmpty) return info;
        again.addAll(ifs);
        alone.addAll([for (final n in ifs) n.key]);
        apart.addAll(left);
        return rest;
      }
      if (whole && left.isNotEmpty) {
        alone.addAll([for (final n in ignored.ifs) n.key]);
        return _readLeaving(part, again);
      }
      unread.addAll(ignored.ifs);
      partly.addAll(left);
      return info;
    }

    final ref = m[r'$ref'];
    if (ref is String) {
      final target = document.locate(node, ref);
      final hash = ref.indexOf('#');
      if (hash >= 0 && ref.startsWith('/', hash + 1)) {
        pointedAt.add(target.node.key);
      }
      final refInfo = readWith(target.node, _reference(target));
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
      final target = document.dynamicReach(node, dynamicRef);
      parts.add(readWith(target.node, _reference(target)));
    }
    parts.insert(0, _own(node, m));
    final allOf = m['allOf'];
    if (allOf is List<Object?>) {
      final allOfNode = node.child('allOf');
      for (var i = 0; i < allOf.length; i++) {
        final member = document.enter(allOfNode.child('$i'));
        parts.add(readWith(member, analyze(member)));
      }
    }
    if (_twiceNot(node) case final inner?) {
      // Its annotations are not of the schema, but its constraints hold.
      final said = analyze(inner);
      parts.add(
        Info(
          node: said.node,
          kinds: said.kinds,
          said: said.said,
          typed: said.typed,
          literals: said.literals,
          doc: Doc(constraints: said.doc.constraints),
          constraint: true,
          admits: said.admits,
        ),
      );
    }
    // What the schema's parts admit before its oneOf and anyOf are met.
    final beforeUnions = [...parts];
    // Whether its anyOf leaves the keyword it is read part by part for
    // ignored ([_meetAll]): it is read whole then.
    bool restIgnored() =>
        !m.containsKey('unevaluatedItems') &&
        parts.any((p) {
          final union = p.union;
          return union != null &&
              !union.exactlyOne &&
              evaluateApart(union.variants);
        });
    final unions = <(List<Variant>, bool)>[];
    for (final (key, exactlyOne) in const [('oneOf', true), ('anyOf', false)]) {
      if (m[key] is! List<Object?>) continue;
      unions.add((_membersOf(node, m, key), exactlyOne));
    }
    for (final (variants, exactlyOne) in unions) {
      parts.add(
        unionInfo(
          node,
          exactlyOne ? _withoutShared(variants) : variants,
          exactlyOne,
          _unionMembers.discriminator(node, m),
          // No member says its kinds: the others pass where it is met.
          passes: variants.every((v) => !says(v.info)),
        ),
      );
    }
    if (perPart && restIgnored()) return null;
    var met =
        _oneOfRest(node, m, [
          ...beforeUnions,
          if (unions.length == 2) parts.last,
        ]) ??
        meet(node, parts);
    // A union of one member is that member, as an allOf one is.
    for (final (variants, _) in unions) {
      if (variants.length == 1) {
        ignoredNots.addAll(_ignoredBy(variants.single.member).nots);
      }
    }
    final conditional = _conditionals.of(node, m);
    final sides = _Sides();
    final read =
        conditional == null ||
            every ||
            (leaving != null && _ignoredBy(node).ownIf)
        ? null
        : _apply(node, () => _conditional(node, m, met, conditional, sides));
    if (read != null && conditional!.everyValue) {
      // else read for every value is what the schema says where none of its
      // values passes if.
      if (_apply(node, () => _ifAdmitsNone(node, node, met))) {
        _unwarn('else ${node.key}', node, [node]);
      } else {
        sides.everyValue[node.key] = node;
      }
    }
    if (read != null) {
      met = read;
      if (sides.ignored.isNotEmpty) {
        partly.addAll(sides.ignored);
        _ignore(
          node,
          (ignored) => ignored.copyWith(ownIf: true),
          undo: (ignored, before) => ignored.copyWith(ownIf: before.ownIf),
        );
      }
    } else if (_conditionals.asks(m)) {
      // Ignored alone where no Dart type says the values `if` does not
      // admit of what the schema admits ([_conditional]).
      if (conditional != null) _stillIgnored(node.key, node, node);
      unread.insert(0, node);
    }
    unread.addAll(again);
    if (perPart && unread.length != 1) return null;
    if (leaving != null) {
      leaving.addAll(unread);
    } else if (unread.isNotEmpty) {
      met = _decide(node, met, unread, partly);
      _unsay(node, apart, partly);
      if (_ignoredBy(node).ifs
          .any((n) => again.contains(n) && !alone.contains(n.key))) {
        return null;
      }
    }
    if (partly.isNotEmpty) {
      partly.forEach((key, c) => _stillIgnored(key, c, node));
      _ignore(
        node,
        (ignored) => ignored.copyWith(partly: partly),
        undo: (ignored, before) => ignored.copyWith(partly: before.partly),
      );
    }
    if (perPart && _ignoredBy(node).ifs.isNotEmpty) return null;
    var result = _dependentKeys(
      node,
      m,
      _dependentAbsent(m, _excluded(node, _evaluated(met))),
    );
    final rejected = m.containsKey('not') ? _acceptance.notValues(node) : null;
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
          ? _restrictNumbers(rest, set)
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

  /// What a reference to [target] admits: the target, by name (an alias),
  /// where it admits what it admits read from the document; written out here
  /// where a `$dynamicRef` in it reaches another schema from here
  /// ([Document.rescoped]).
  Info _reference(Located target) {
    // What the target says of itself (its title, description, default)
    // documents its type, not what refers to it.
    final info = analyze(target.node).copyWith(doc: Doc.none);
    if (document.rescoped(target.node)) return info;
    return info.copyWith(alias: target.node, constraint: true);
  }

  /// The value of a property or item [read] reads, of the schema being read
  /// (in [restrict], [_mayAdmit], [_adds], [_keysAdmitNone], [_meetNowhere]
  /// or [_valueAt]): `null` where it cannot be read yet, as it reaches that
  /// schema (`next` of `Node: { properties: { next: { $ref: Node } } }`), or
  /// meets an error, which is reported where it is read again. Where a `not`
  /// or `if` is applied ([_apply]), it is `null` too where one of [of], the
  /// schemas that say the value, reaches the schema with it, whichever is
  /// read first. A comparison of Dart types gives no [of].
  T? _readNow<T extends Object>(List<Node> of, T Function() read) {
    for (final c in _applying) {
      if (of.any((n) => _references.reaches(n, c))) return null;
    }
    try {
      return read();
    } on GenerateError {
      return null;
    }
  }

  /// What [read] makes of a schema with the `not` or `if` of the schema at
  /// [c], which asks nothing of a value that reaches [c] ([_readNow]).
  T _apply<T>(Node c, T Function() read) {
    final outer = _applying;
    _applying = [...outer, document.enter(c)];
    try {
      return read();
    } finally {
      _applying = outer;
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
    if (type is String || type is List<Object?>) {
      kinds = Kind.ofType(type);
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

    final doubleFormat = saysDouble(m);
    final contentMediaType = m['contentMediaType'];
    if (_version.isJsonSchema &&
        contentMediaType is String &&
        !isMediaType(contentMediaType)) {
      throw GenerateError(
        childAt(node, 'contentMediaType'),
        'not a media type',
      );
    }
    final binary = saysBytes(m, _version, binaryFormat: binaryFormat);

    final object = objectAsks
        ? objectFacet(
            _evaluations,
            node,
            m,
            perPart:
                m.containsKey('unevaluatedProperties') &&
                _perPart.contains(cacheKey(node)),
          )
        : null;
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
        (_readNow(items, () => analyze(items.single))?.isNever ?? false)) {
      items = [];
      closed = true;
    }
    final minItems = countOf(m['minItems']);
    var maxItems = countOf(m['maxItems']);
    // uniqueItems: past the prefix, no more items than the values items
    // lists.
    if (m['uniqueItems'] == true && !closed && it is Map<String, Object?>) {
      final values = _listing.listed(node.child(itemsKey));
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
          by: node,
        );
      }
      // The cases of what evaluates the items are read, past those of
      // `contains`, where they are not too many.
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
      if (read) said = contains.unowedCounts(node);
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
    return contains.facet(node, m, own);
  }

  // `oneOf`: the values two members admit left out ([withoutShared]).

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
        // Another variant of the same member: a value is of that member once.
        if (d.member.key == v.member.key) continue;
        // Where that is not told of a whole member, it is of the kinds it
        // admits every value of.
        // Of a member that admits every value, the one of the sets it leaves
        // that has values, as `not` leaves them ([_oneOfRest]).
        final sets = refuter.admitsEvery(v.member)
            ? _leaves(node, d.member, left)
            : null;
        final set = sets != null && sets.length == 1
            ? sets.single
            : refuter.refuted(d.member, [node]) ??
                  ValueSet(kinds: Kind.all & ~_listing.wholeKinds(d.member));
        left = _kept(left, set);
        // Of two that ask only keys of the same values, the objects with
        // every key [d] asks are of both: those without the one that is not
        // required are left, and none where each is.
        final asked = d.keys;
        final own = v.keys;
        if (asked != null && own != null && asked.beside == own.beside) {
          final names = {
            for (final k in asked.names)
              if (!requires(left, k)) k,
          };
          if (names.length < 2) {
            left = _kept(
              left,
              ValueSet(
                kinds: Kind.all & ~Kind.object & ~passedByBoth(asked, own),
                objects: names.isEmpty ? null : Keys(const {}, names),
              ),
            );
          }
        }
      }
      if (!left.isNever) kept.add(v.admitting(left));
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
    // The others that leave the fewest first: one that leaves none admits
    // every value of [v].
    final others = [
      for (final other in variants)
        if (other.member.key != v.member.key)
          ?_leaves(node, other.member, v.info),
    ]..sort((a, b) => a.length - b.length);
    // Whether the others from [from] on leave a value of [part]: it is in a
    // set of each, and the first found is enough.
    bool left(Info part, int from) =>
        from == others.length ||
        others[from].any((set) {
          final kept = _kept(part, set);
          return !kept.isNever && left(kept, from + 1);
        });
    return !left(v.info, 0);
  }

  /// The kinds, but objects, of which two members that ask keys as [a] and
  /// [b] say admit the same values: those of the one `$ref` beside which they
  /// ask them, where neither asks anything of that kind.
  int passedByBoth(MemberKeys a, MemberKeys b) =>
      a.beside == null || a.beside != b.beside
      ? 0
      : [...a.asks, ...b.asks].fold(
          Kind.all & ~Kind.object,
          (kinds, asked) => kinds & refuter.wholeKinds(asked),
        );

  /// Whether every object [info] admits has [key].
  bool requires(Info info, String key) =>
      info.union?.variants.every((v) => requires(v.info, key)) ??
      info.object?.required.contains(key) ??
      false;

  /// The sets of values the `oneOf` member at [member] of the schema at
  /// [node] leaves, where one set does not say what it leaves: those that
  /// have a value of [info]. `null` where no Dart type says them.
  List<ValueSet>? _leaves(Node node, Node member, Info info) {
    final left = refuter.refuted(member, [node]);
    final sets = left == null ? refuter.refutedTerms(member, [node]) : [left];
    if (sets == null) return null;
    return [
      for (final set in sets)
        if (!_kept(info, set).isNever) set,
    ];
  }

  /// [info] kept to [set], where a Dart type says that ([restrict]).
  Info _kept(Info info, ValueSet set) => _restrictNumbers(info, set) ?? info;

  /// [restrict], with the integers where [set] has the other numbers alone:
  /// no Dart type says those, but one may say what else [set] leaves out.
  Info? _restrictNumbers(Info info, ValueSet set) =>
      restrict(info, set) ??
      (set.kinds & Kind.number == Kind.fraction
          ? restrict(info, set.union(ValueSet(kinds: Kind.integer))!)
          : null);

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
    _Sides sides,
  ) {
    final info = _bothWays(
      _partsOf(node),
      sides,
      (own) => _conditionalSides(node, m, s, read, own),
    );
    if (info != null) {
      _decideInside(node, s, sides);
      _settle(node, sides);
    }
    return info;
  }

  /// Keeps in [sides] whether each `not` and `if` in a property that the `if`, `then`
  /// and `else` of the schema at [c] state, and those in them, is decided by
  /// the values of [met], which that is read with: it is not ignored then,
  /// also where no type is made of the side it is in.
  void _decideInside(Node c, Info met, _Sides sides) {
    void inside(Node part, Info met, Info said) {
      if (met.union case final union?) {
        for (final v in union.variants) {
          inside(part, v.info, said);
        }
      }
      final object = met.object;
      final stated = said.object;
      if (object == null || stated == null) return;
      for (final MapEntry(:key, value: facet) in stated.properties.entries) {
        final here = [
          for (final s in facet.schemas)
            if (_within(document.enter(s), part)) s,
        ];
        if (here.isEmpty) continue;
        final own = _readNow(here, () => meetNodes(part, here));
        final property = object.properties[key];
        final others = othersAt(object, key) ?? const <Node>[];
        final value = property == null
            ? _readNow(others, () => meetNodes(part, others))
            : _readNow(_schemasOf(property), () => propertyInfo(property));
        if (own == null || value == null) continue;
        void decided(String key, Node n, bool applied) {
          final before = sides.inside[key]?.$2 ?? true;
          sides.inside[key] = (n, before && applied);
        }

        _withIgnored(here, value, (n, applied) {
          decided('not ${n.key}', n, applied);
        });
        for (final s in here) {
          for (final MapEntry(:key, value: n) in _ifsIgnoredBy(s).entries) {
            decided(key, n, _decidesEach(key, n, value));
          }
        }
        inside(part, value, own);
      }
    }

    // What reading them warns of is warned of where they are read.
    void parts(Node c) {
      for (final part in _partsOf(c)) {
        inside(part, met, analyze(part));
        if (part.map?.containsKey('if') ?? false) parts(part);
      }
    }

    speculate(() => parts(c));
  }

  /// What [_conditional] reads, with what the sides apply and leave kept in
  /// [sides].
  Info? _conditionalSides(
    Node node,
    Map<String, Object?> m,
    Info s,
    Conditional read,
    _Sides sides,
  ) {
    final ifNode = node.child('if');
    final thenNode = m.containsKey('then') ? node.child('then') : null;
    final elseNode = m.containsKey('else') ? node.child('else') : null;
    final thenInfo = thenNode == null ? null : _sideOf(thenNode, sides).$1;
    final elseInfo = elseNode == null ? null : _sideOf(elseNode, sides).$1;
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
      sides,
    );
    final firstWhole = first.doc.orElse(thenDoc);
    first = _nested(node, first.copyWith(doc: thenDoc), [?thenNode], sides);
    final otherwise = elseInfo == null
        ? s
        : _withPartNots(
            node,
            meet(node, [s, elseInfo.copyWith(doc: Doc.none)]),
            [elseNode!],
            sides,
          );
    final refuted = read.refuted;
    final restricted = refuted == null ? null : restrict(otherwise, refuted);
    if (refuted != null && restricted == null) return null;
    final secondWhole = (restricted ?? otherwise).doc.orElse(elseDoc);
    final second = _nested(
      node,
      _declaring(restricted ?? otherwise, [ifNode]).copyWith(doc: elseDoc),
      [?elseNode],
      sides,
    );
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
    // Of kinds told apart, it may be a reference's type still.
    return unionInfo(
      node,
      variants,
      restricted != null,
      null,
      doc: s.doc,
      readOnly: s.readOnly,
      writeOnly: s.writeOnly,
      passes: variants.any((v) => !says(v.info)),
    ).copyWith(refs: [?s.alias, ...s.refs]);
  }

  /// [region], the values the schema at [node] admits on one side of an
  /// `if`, with the `if` / `then` / `else` that the schemas [read] there
  /// ignore alone read where [region] decides them ([_readDecided]).
  Info _nested(Node node, Info region, List<Node> read, _Sides sides) {
    for (final n in read) {
      final (_, unread) = _sideOf(n, sides);
      if (unread.isEmpty) continue;
      final List<Node> left;
      (region, left) = _readDecided(node, region, unread, sides);
      final alone = {for (final c in _ignoredBy(n).ifs) c.key};
      for (final c in left) {
        sides.left['if ${c.key}'] = c;
        if (!alone.contains(c.key)) sides.loses = true;
      }
    }
    return region;
  }

  /// What the schema at [part], one of a side, admits, and the `if` / `then`
  /// / `else` to read with the values of that side: those it ignores alone,
  /// and, where [_Sides.whole], each where it reads one only in part
  /// ([Ignored.partly]).
  (Info, List<Node>) _sideOf(Node part, _Sides sides) {
    final info = analyze(part);
    if (!sides.whole || _partlyOf(part).isEmpty) {
      return (info, _ignoredBy(part).ifs);
    }
    return sides.apart[cacheKey(part)] ??= () {
      final unread = <Node>[];
      return (_readLeaving(part, unread), unread);
    }();
  }

  /// [read] with the `if`s that the schemas at [parts], those of the sides,
  /// read alone and only in part ([Ignored.partly]) read with the values of
  /// their side; where there is none, and where that loses one, as they are.
  Info? _bothWays(
    List<Node> parts,
    _Sides sides,
    Info? Function(_Sides own) read,
  ) {
    final partly = speculate(() {
      final all = <String, Node>{};
      for (final p in parts) {
        analyze(p);
        all.addAll(_partlyOf(p));
      }
      return all;
    });
    if (partly.isNotEmpty) {
      final info = sides.reading(_attempt, read, whole: true);
      if (info != null) {
        sides.alone.addAll(partly);
        return info;
      }
    }
    return sides.reading(_attempt, read);
  }

  /// Takes back the warnings of the `not`s and the `if`s of the schema at
  /// [node] that every side with them reads ([sides]), and warns of the `if`s
  /// whose `else` is read for every value.
  void _settle(Node node, _Sides sides) {
    _unsay(node, sides.alone, sides.ignored);
    for (final MapEntry(:key, value: (n, decided)) in sides.inside.entries) {
      if (decided) _unwarn(key, n, [node]);
    }
    for (final n in sides.nots.values) {
      final key = 'not ${n.key}';
      if (!sides.left.containsKey(key)) _unwarn(key, n, [node]);
    }
    for (final c in sides.ifs.values) {
      if (!sides.left.containsKey('if ${c.key}')) _unwarn(c.key, c, [node]);
      final key = 'else ${c.key}';
      if (sides.everyValue.containsKey(c.key)) {
        _stillIgnored(key, c, node);
      } else {
        _unwarn(key, c, [node]);
      }
    }
  }

  // `if` / `then` / `else` that a schema ignores alone ([Ignored.ifs]), read
  // where what the schema it is read in admits decides which part holds.

  /// [met], what the schema at [node] admits with the `if` / `then` /
  /// `else` of each of [unread] (it, or schemas its `allOf` lists in it)
  /// ignored, with those read whose part [met] decides ([_decided]), their
  /// warnings taken back; those left are kept for a schema [node] is in the
  /// `allOf` of to read. What the sides read leave ignored is added to
  /// [partly].
  Info _decide(
    Node node,
    Info met,
    List<Node> unread,
    Map<String, Node> partly,
  ) {
    final sides = _Sides();
    final List<Node> left;
    (met, left) = _readDecided(node, met, unread, sides);
    _settle(node, sides);
    partly.addAll(sides.ignored);
    if (left.isNotEmpty) {
      for (final c in left) {
        _stillIgnored(c.key, c, node);
      }
      // Those there before are of a reading that a cycle ended ([_readNow]):
      // the schema is read anew.
      _ignore(
        node,
        (ignored) => ignored.copyWith(ifs: left),
        undo: (ignored, _) => ignored.copyWith(ifs: const []),
      );
    }
    return met;
  }

  /// [met], what the schema at [node] admits with the `if` / `then` /
  /// `else` of each of [unread] ignored, with those read whose part [met]
  /// decides ([_decided]); and those left, whose keys [met] declares all the
  /// same ([_declaring]).
  (Info, List<Node>) _readDecided(
    Node node,
    Info met,
    List<Node> unread,
    _Sides sides,
  ) {
    var left = unread;
    var changed = true;
    while (changed && left.isNotEmpty) {
      changed = false;
      final next = <Node>[];
      for (final (i, c) in left.indexed) {
        final waiting = _waiting;
        _waiting += next.length + left.length - i - 1;
        final whole = met;
        final decided = _apply(c, () {
          final read = _decided(
            node,
            c,
            _undeclaring(whole, _partsOf(c)),
            sides,
          );
          if (read != null) _decideInside(c, whole, sides);
          return read;
        });
        _waiting = waiting;
        if (decided == null) {
          next.add(c);
          continue;
        }
        met = decided;
        changed = true;
        sides.ifs[c.key] = c;
      }
      left = next;
    }
    for (final c in left) {
      met = _declaring(met, _partsOf(c));
    }
    return (met, left);
  }

  // The keys that schemas no type says declare ([ObjectFacet.conditional]).

  /// The `if`, `then` and `else` the schema at [c] has.
  static List<Node> _partsOf(Node c) => [
    for (final k in const ['if', 'then', 'else'])
      if (c.map!.containsKey(k)) c.child(k),
  ];

  /// [info] with the keys the schemas at [parts] declare, which apply to
  /// some of its objects and are not read: [info] itself where each
  /// is a property already. One that another such schema declares is of both:
  /// that one may still be read ([_undeclaring]).
  Info _declaring(Info info, List<Node> parts) {
    // Nothing they say but the keys is read: nor warned of.
    final declared = speculate(
      () => [for (final p in parts) _declaredIn(p, analyze(p))],
    );
    return _withDeclared(info, declared, dropped: false);
  }

  /// [info] with those of [schemas] that declare a key its objects
  /// ([_adding]) and arrays ([_addingItems]) do not have, which are put in
  /// [adding] by where each is.
  Info _withDeclared(
    Info info,
    List<ConditionalKeys> schemas, {
    required bool dropped,
    Map<String, ConditionalKeys>? adding,
  }) {
    List<ConditionalKeys> joined(
      List<ConditionalKeys> has,
      List<ConditionalKeys> added,
    ) {
      for (final s in added) {
        adding?[cacheKey(s.at)] = s;
      }
      return added.isEmpty ? has : [...has, ...added];
    }

    return _conditionally(
      info,
      (o) => joined(o.conditional, _adding(o, schemas, dropped: dropped)),
      (a) => joined(a.conditional, _addingItems(a, schemas, dropped: dropped)),
    );
  }

  /// Those of [schemas] that [object] does not have and that declare a key
  /// no property of it does, or one inside the value of a key of it
  /// ([_insideOf]); where [dropped], a key that a class of it drops, as a map
  /// and a class with the other keys do not.
  List<ConditionalKeys> _adding(
    ObjectFacet object,
    List<ConditionalKeys> schemas, {
    required bool dropped,
  }) {
    final properties = object.properties;
    final others =
        !dropped ||
        !object.saysOthers &&
            (properties.isNotEmpty || object.required.isNotEmpty);
    bool adds(ConditionalKeys s) =>
        others && s.keys.keys.any((key) => !properties.containsKey(key)) ||
        properties.entries.any(
          (e) => _addsInside(
            () => propertyInfo(e.value),
            saidOfKey([s], e.key),
            dropped: dropped,
          ),
        ) ||
        object.required.any(
          (key) =>
              !properties.containsKey(key) &&
              _addsInside(
                () => meetNodes(s.at, othersAt(object, key) ?? const []),
                saidOfKey([s], key),
                dropped: dropped,
              ),
        ) ||
        [
          ?object.additional,
          for (final (_, schema) in object.patterns) [schema],
        ].any(
          (schemas) => _addsInside(
            () => meetNodes(s.at, schemas),
            saidOfOthers([s], object),
            dropped: dropped,
          ),
        );
    return [
      for (final s in schemas)
        if (!object.conditional.any((t) => t.at.key == s.at.key) && adds(s)) s,
    ];
  }

  /// Those of [schemas] that [array] does not have and that declare a key
  /// inside its items, as [_adding] says of objects.
  List<ConditionalKeys> _addingItems(
    ArrayFacet array,
    List<ConditionalKeys> schemas, {
    required bool dropped,
  }) {
    bool adds(ConditionalKeys s) =>
        [
          for (final (i, schemas) in array.prefix.indexed) (schemas, i),
          if (!array.closed) (array.items, null),
        ].any(
          (item) => _addsInside(
            () => anyOfItem(s.at, array, meetNodes(s.at, item.$1), item.$2),
            saidOfItem([s], array, item.$2),
            dropped: dropped,
          ),
        );

    return [
      for (final s in schemas)
        if (!array.conditional.any((t) => t.at.key == s.at.key) && adds(s)) s,
    ];
  }

  /// Whether what [facets] say of the value [of] gives declares a key it does
  /// not ([_adding]). One that cannot be read yet ([_readNow]) may.
  bool _addsInside(
    Info Function() of,
    List<PropertyFacet> facets, {
    required bool dropped,
  }) {
    if (facets.isEmpty) return false;
    // What is read here compares apart.
    final outer = _compared;
    _compared = null;
    final inside = _readNow(const [], () => _insideOf(facets));
    final value = _readNow(const [], of);
    _compared = outer;
    if (inside == null || value == null) return true;
    if (inside.isEmpty) return false;
    // Compared again inside itself (recursive schemas), it adds nothing the
    // comparison under way does not find; nor beside it, as one that adds a
    // key ends the whole comparison.
    final pair = '${_declaringKey(inside)} → ${identity(value)}';
    final compared = _compared ??= {};
    if (!compared.add(pair) || !_comparing.add(pair)) {
      _compared = outer;
      return false;
    }
    bool adds(Info info) => switch (info.union) {
      final union? => union.variants.any((v) => adds(v.info)),
      _ =>
        info.effectiveKinds & Kind.object != 0 &&
                _adding(
                  info.object ?? ObjectFacet(),
                  inside,
                  dropped: dropped,
                ).isNotEmpty ||
            info.effectiveKinds & Kind.array != 0 &&
                _addingItems(
                  info.array ?? ArrayFacet(),
                  inside,
                  dropped: dropped,
                ).isNotEmpty,
    };
    try {
      return adds(value);
    } finally {
      _comparing.remove(pair);
      _compared = outer;
    }
  }

  /// The keys that [facets], what schemas not read say of one value, declare
  /// inside it, by where each is: once, though a recursive schema reaches it
  /// again at each level.
  List<ConditionalKeys> _insideOf(Iterable<PropertyFacet> facets) {
    final inside = <String, ConditionalKeys>{};
    for (final f in facets) {
      final info = propertyInfo(f);
      // A `$ref` declares what its schema does, wherever it is.
      final at = info.alias ?? _facetNode(f);
      final declared = _declaredIn(at, info);
      if (declared.keys.isEmpty &&
          declared.others.isEmpty &&
          declared.arrays.isEmpty) {
        continue;
      }
      final known = inside[cacheKey(at)];
      if (known == null) {
        inside[cacheKey(at)] = declared;
      } else {
        _join(known, declared);
      }
    }
    return [...inside.values];
  }

  /// Adds what [other] declares to [declared], each once.
  static void _join(ConditionalKeys declared, ConditionalKeys other) {
    void add<T>(List<T> all, List<T> more) =>
        all.addAll([...more.where((x) => !all.contains(x))]);
    other.keys.forEach((key, facets) => add(declared.keys[key] ??= [], facets));
    add(declared.others, other.others);
    add(declared.arrays, other.arrays);
  }

  /// What [schemas] are known by, in whatever order they are.
  String _declaringKey(Iterable<ConditionalKeys> schemas) =>
      ([for (final s in schemas) cacheKey(s.at)]..sort()).join(' & ');

  /// The value of the property [key] of [object] ([propertyInfo]), with the
  /// keys that its schemas not read ([ObjectFacet.conditional]) declare
  /// inside it, where its class would drop them.
  Info valueAt(ObjectFacet object, String key) => declaringInside(
    propertyInfo(object.properties[key]!),
    saidOfKey(object.conditional, key),
  );

  /// [value], of a key or an item, with the keys that [facets], what schemas
  /// not read say of it, declare inside it, where its class would drop them.
  Info declaringInside(Info value, List<PropertyFacet> facets) {
    if (facets.isEmpty) return value;
    final inside = speculate(() => _insideOf(facets));
    // Those that add a key to an object of the value.
    final adding = <String, ConditionalKeys>{};
    final declared = _withDeclared(
      value,
      inside,
      dropped: true,
      adding: adding,
    );
    if (identical(declared, value)) return value;
    final by = _declaringKey(adding.values);
    return declared.copyWith(
      meets: Meets(
        '${identity(value)} declaring $by',
        '${identity(value, inOrder: true)} declaring $by',
        declaring: value,
      ),
    );
  }

  /// [info] without the schemas at [parts] among those it declares keys of
  /// ([_declaring]).
  Info _undeclaring(Info info, List<Node> parts) {
    List<ConditionalKeys> left(List<ConditionalKeys> schemas) {
      final others = [
        for (final s in schemas)
          if (!parts.any((p) => p.key == s.at.key)) s,
      ];
      return others.length == schemas.length ? schemas : others;
    }

    return _conditionally(
      info,
      (o) => left(o.conditional),
      (a) => left(a.conditional),
    );
  }

  /// [info] with what [ofObject] and [ofArray] make of the
  /// [ObjectFacet.conditional] of its objects and the
  /// [ArrayFacet.conditional] of its arrays, in each of its variants; [info]
  /// itself where that changes none.
  Info _conditionally(
    Info info,
    List<ConditionalKeys> Function(ObjectFacet object) ofObject,
    List<ConditionalKeys> Function(ArrayFacet array) ofArray,
  ) {
    final union = info.union;
    final Info changed;
    if (union != null) {
      final variants = [
        for (final v in union.variants)
          v.admitting(_conditionally(v.info, ofObject, ofArray)),
      ];
      if (variants.indexed.every(
        (v) => identical(v.$2.info, union.variants[v.$1].info),
      )) {
        return info;
      }
      changed = info.copyWith(
        union: UnionFacet(
          variants,
          exactlyOne: union.exactlyOne,
          discriminator: union.discriminator,
          passes: union.passes,
        ),
      );
    } else {
      if (info.literals != null) return info;
      ObjectFacet? object;
      if (info.effectiveKinds & Kind.object != 0) {
        final of = info.object ?? ObjectFacet();
        final schemas = ofObject(of);
        if (!identical(schemas, of.conditional)) {
          object = of.withConditional(schemas);
        }
      }
      ArrayFacet? array;
      if (info.effectiveKinds & Kind.array != 0) {
        final of = info.array ?? ArrayFacet();
        final schemas = ofArray(of);
        if (!identical(schemas, of.conditional)) {
          array = of.withConditional(schemas);
        }
      }
      if (object == null && array == null) return info;
      changed = info.copyWith(object: object, array: array, constraint: true);
    }
    return changed.copyWith(
      clearAlias: true,
      refs: [?info.alias, ...info.refs],
    );
  }

  /// The keys of the objects of [info] that it names, as a property (with
  /// what it says of it: `false` too, as the objects it does not apply to
  /// may have the key), or a key it requires, in each of its variants, with
  /// those it declares so itself; and what it says of the values of its
  /// other keys and of its items, where more may be declared. The schema is
  /// that at [at].
  ConditionalKeys _declaredIn(Node at, Info info) {
    final declared = (
      at: at,
      keys: <String, List<PropertyFacet>>{},
      others: <ObjectFacet>[],
      arrays: <ArrayFacet>[],
    );
    for (final v in info.union?.variants ?? const <Variant>[]) {
      _join(declared, _declaredIn(at, v.info));
    }
    if (info.object case final object?
        when info.effectiveKinds & Kind.object != 0) {
      _join(declared, (
        at: at,
        keys: {
          for (final MapEntry(:key, :value) in object.properties.entries)
            key: [value],
          for (final key in object.required)
            if (!object.properties.containsKey(key)) key: const [],
        },
        others: [
          if ((object.additional?.isNotEmpty ?? false) ||
              object.patterns.isNotEmpty)
            object,
        ],
        arrays: const [],
      ));
      for (final s in object.conditional) {
        _join(declared, s);
      }
    }
    if (info.array case final array?
        when info.effectiveKinds & Kind.array != 0) {
      if (array.items.isNotEmpty || array.prefix.isNotEmpty) {
        declared.arrays.add(array);
      }
      for (final s in array.conditional) {
        _join(declared, s);
      }
    }
    return declared;
  }

  /// What the schemas [object] does not say ([ObjectFacet.conditional])
  /// document [key] with: its title, description and default, as the first
  /// that states one has it. Read without keeping what it reads.
  Doc conditionalDoc(ObjectFacet object, String key) => speculate(() {
    var doc = Doc.none;
    for (final s in object.conditional) {
      for (final facet in s.keys[key] ?? const <PropertyFacet>[]) {
        doc = doc.orElse(propertyInfo(facet).doc.withConstraints(const {}));
      }
    }
    return doc;
  });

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
  Info? _decided(Node node, Node c, Info met, _Sides sides) {
    final apart = _perPart.contains(cacheKey(node));
    final parts = _partsOf(c);
    return _bothWays(
          parts,
          sides,
          (own) => _decidedWhole(node, c, met, own, apart: apart),
        ) ??
        _bothWays(
          parts,
          sides,
          (own) => _byKind(node, c, met, own, apart: apart),
        );
  }

  /// [met] with the `if` / `then` / `else` of the schema at [c] read in the
  /// values of each kind [met] has apart ([_decidedWhole]; `null` with the
  /// first kind), where each decides it: a union of the kinds, in their
  /// order. A union with a variant at most for each kind (what an `if` before
  /// this one made) is read in each; it is [met] still, a reference's target
  /// too, where that adds nothing to any ([_adds]). `null` where one does not
  /// decide it, and where [met] has one kind, is another union or a list of
  /// values.
  Info? _byKind(
    Node node,
    Node c,
    Info met,
    _Sides sides, {
    required bool apart,
  }) {
    if (met.literals != null) return null;
    if (met.union case final union?) {
      var seen = 0;
      var same = true;
      final read = <Variant>[];
      for (final v in union.variants) {
        final kinds = v.info.effectiveKinds & ~Kind.nul;
        if (seen & kinds != 0) return null;
        seen |= kinds;
        final whole = _decidedWhole(node, c, v.info, sides, apart: apart);
        final decided = whole ?? _byKind(node, c, v.info, sides, apart: apart);
        if (decided == null) return null;
        same = same && !_adds(decided, v.info);
        // One of several kinds is a variant for each.
        final kindsOf = whole == null ? decided.union?.variants : null;
        for (final info in kindsOf?.map((k) => k.info) ?? [decided]) {
          if (!info.isNever) read.add(v.admitting(info));
        }
      }
      if (same) return met;
      return partsLeft(
        node,
        met,
        read,
        union.exactlyOne,
        union.discriminator,
        passes: union.passes,
      );
    }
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
    final regions = <Variant>[];
    for (var i = 0; i < groups.length; i++) {
      final k = groups[i] | (i == 0 ? kinds & Kind.nul : 0);
      // Whole kinds of what is neither a union nor a list of values.
      final region = restrict(met, ValueSet(kinds: k))!;
      final decided = _decidedWhole(node, c, region, sides, apart: apart);
      if (decided == null) return null;
      if (!decided.isNever) {
        regions.add(Variant(c, decided.copyWith(doc: Doc.none)));
      }
    }
    return partsLeft(node, met, regions, true, null);
  }

  /// [met] with the `if` / `then` / `else` of the schema at [c] read where
  /// [met] as a whole decides it (see [_decided]); [apart], by the readings
  /// that read the parts with what each evaluates, where [met] has objects or
  /// arrays that the schema at [node] says what is left of.
  Info? _decidedWhole(
    Node node,
    Node c,
    Info met,
    _Sides sides, {
    required bool apart,
  }) {
    final kinds = met.effectiveKinds;
    apart =
        apart &&
        (kinds & Kind.object != 0 &&
                node.map!.containsKey('unevaluatedProperties') ||
            kinds & Kind.array != 0 &&
                node.map!.containsKey('unevaluatedItems'));
    // [region] with the schemas [read] say of it.
    Info side(Info region, List<Node> read) => _nested(
      node,
      _withPartNots(
        node,
        meet(node, [region, for (final n in read) _sideOf(n, sides).$1]),
        read,
        sides,
      ),
      read,
      sides,
    );
    final m = c.map!;
    final ifNode = c.child('if');
    // Whether if admits each of the values [met] lists, or none of them.
    final listed = met.literals;
    final verdicts = listed == null || listed.isEmpty
        ? const <bool?>{}
        : {for (final v in listed) _acceptance.acceptsAt(ifNode, v)};
    final admitted = verdicts.length == 1 ? verdicts.single : null;
    // Where if admits some of them and not the others: those it admits
    // with then, and the others with else.
    if (verdicts.length == 2 && !verdicts.contains(null)) {
      final admits = [
        for (final v in listed!) _acceptance.acceptsAt(ifNode, v),
      ];
      Info listedSide(bool passes, String part) {
        final region = restrict(
          met,
          ValueSet(
            values: [
              for (var i = 0; i < listed.length; i++)
                if (admits[i] == passes) listed[i],
            ],
          ),
        )!;
        return m.containsKey(part) ? side(region, [c.child(part)]) : region;
      }

      final parts = [listedSide(true, 'then'), listedSide(false, 'else')];
      // The values either side keeps, in the order they are listed in.
      return restrict(
        met,
        ValueSet(
          values: [
            for (final v in listed)
              if (parts.any((p) => _mayAdmit(p, v))) v,
          ],
        ),
      )!;
    }
    if (admitted == false || _ifAdmitsNone(node, c, met)) {
      if (!m.containsKey('else')) return _declaring(met, [ifNode]);
      return _declaring(side(met, [c.child('else')]), [
        ifNode,
      ]).copyWith(doc: met.doc);
    }
    // An if that asks nothing of the kinds [met] is admits every value.
    final refuted = met.effectiveKinds & ~refuter.wholeKinds(ifNode) == 0
        ? ValueSet()
        : refuter.refuted(ifNode, [c, node]);
    final always =
        admitted == true ||
        (refuted != null &&
            speculate(() {
              final rest = restrict(met, refuted);
              return rest != null && admitsNone(rest);
            }));
    if (always) {
      // Of values if admits each of, it says nothing more.
      return side(met, [
        if (admitted != true) ifNode,
        if (m.containsKey('then')) c.child('then'),
      ]).copyWith(doc: met.doc);
    }
    if (!apart && _addsNothingSaid(node, c, met, refuted)) {
      return _declaring(met, _partsOf(c));
    }
    return _partsRead(node, c, met, refuted, sides, apart: apart);
  }

  /// [met], what the schema at [node] admits, with the `if` / `then` /
  /// `else` of the schema at [c] read where its parts, each met with [met]
  /// and with what it evaluates ([_evaluated]), make one Dart type: the
  /// other where one admits no value, as an anyOf where they are lists of
  /// one list type ([listsMerge]), and as a union of a class each where they
  /// and [met] are objects alone ([objectsAlone]), documented by `then` and
  /// `else`. The part of `else` has the values `if` does not admit
  /// ([refuted]); where no Dart type says them, every value, with a warning
  /// where it has one `if` may admit ([_ifAdmitsNoneOf]), which without
  /// `else` is the schema: not read. Unless [apart], one shape where they
  /// differ in the value of one property alone ([_byProperty]). `null` where
  /// they do not make one; what the parts say that no Dart type does is
  /// ignored alone.
  Info? _partsRead(
    Node node,
    Node c,
    Info met,
    ValueSet? refuted,
    _Sides sides, {
    required bool apart,
  }) {
    final m = c.map!;
    final ifNode = c.child('if');
    final thenNode = m.containsKey('then') ? c.child('then') : null;
    final elseNode = m.containsKey('else') ? c.child('else') : null;
    final parts = [ifNode, ?thenNode];
    // What an if in a side evaluates is known once that is read.
    Info evaluated(Info side, Node? of) =>
        _waiting > 0 || (of != null && _sideOf(of, sides).$2.isNotEmpty)
        ? side
        : _evaluated(side);
    final asked = _withPartNots(
      node,
      meet(node, [met, for (final n in parts) _sideOf(n, sides).$1]),
      parts,
      sides,
    );
    var first = evaluated(asked, thenNode);
    final otherwise = evaluated(
      elseNode == null
          ? met
          : _withPartNots(
              node,
              meet(node, [met, _sideOf(elseNode, sides).$1]),
              [elseNode],
              sides,
            ),
      elseNode,
    );
    final restricted = refuted == null ? null : restrict(otherwise, refuted);
    var second = restricted ?? otherwise;
    final unsaid =
        restricted == null &&
        !admitsNone(second) &&
        !_ifAdmitsNoneOf(node, c, second);
    if (unsaid && elseNode == null) return null;
    // Of several kinds, objects are read apart ([_byKind]): told before the
    // ifs in the sides are read, which are read there.
    if (!objectsAlone(met) &&
        !listsMerge(first, second) &&
        !admitsNone(first) &&
        !admitsNone(second) &&
        (apart ||
            restricted == null ||
            _byProperty(first, second, refuted!) == null)) {
      return null;
    }
    first = _nested(node, first, [?thenNode], sides);
    second = _nested(node, second, [?elseNode], sides);
    if (unsaid) sides.everyValue[c.key] = c;
    final one = apart || restricted == null
        ? null
        : _byProperty(first, second, refuted!);
    if (one != null) return one.copyWith(doc: met.doc);
    if (_waiting == 0) {
      first = _evaluated(first);
      second = _evaluated(second);
    }
    second = _declaring(second, [ifNode]);
    if (admitsNone(first)) return second.copyWith(doc: met.doc);
    if (admitsNone(second)) return first.copyWith(doc: met.doc);
    final lists = listsMerge(first, second);
    if (!lists &&
        !(objectsAlone(met) && objectsAlone(first) && objectsAlone(second))) {
      return null;
    }
    // Objects are a class each, documented by then and else; lists one
    // list. Values of other kinds pass parts that do not say their kinds.
    return unionInfo(
      node,
      [
        Variant(
          thenNode ?? ifNode,
          first.copyWith(
            doc: lists || thenNode == null ? Doc.none : analyze(thenNode).doc,
          ),
        ),
        Variant(
          elseNode ?? ifNode,
          second.copyWith(
            doc: lists || elseNode == null ? Doc.none : analyze(elseNode).doc,
          ),
        ),
      ],
      !lists && restricted != null && _apartOf(asked, refuted!),
      null,
      readOnly: met.readOnly,
      writeOnly: met.writeOnly,
      passes: !says(first) || !says(second),
    ).copyWith(doc: met.doc);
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

  /// [first] and [second], the parts of an `if` / `then` / `else` with what
  /// the schema admits, as one shape: the values `if` does not admit
  /// ([refuted]) are the objects with a value of one key it rejects, and the
  /// parts differ in that key alone ([_oneShape]). `null` where they do not.
  Info? _byProperty(Info first, Info second, ValueSet refuted) {
    final keys = refuted.objects;
    if (keys == null ||
        refuted.kindsOf != Kind.object ||
        keys.present.length != 1 ||
        keys.absent.isNotEmpty) {
      return null;
    }
    final key = keys.present.single;
    if (keys.values.length != 1 || !keys.values.containsKey(key)) return null;
    if (admitsNone(second)) return first;
    if (admitsNone(first)) return second;
    return _oneShape(first, second, key);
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
        evaluatesRest: x.evaluatesRest,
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
        conditional: joinConditional(x.conditional, y.conditional),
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
        (k) => _kindsAt(region, k, part),
        binaryFormat: binaryFormat,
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
        if (before == null || after == null) {
          // Bounds leave one that cannot be read yet as it is where they
          // reject none of the values it lists.
          final object = region.object ?? ObjectFacet();
          final property = object.properties[key];
          final schemas = property == null
              ? othersAt(object, key)
              : _schemasOf(property);
          final bounds = part.child('properties').child(key);
          if (schemas == null ||
              schemas
                  .expand(_mentioned)
                  .any(
                    (v) =>
                        _acceptance.acceptsAt(bounds, v) == false &&
                        schemas.every(
                          (s) => _acceptance.acceptsAt(s, v) != false,
                        ),
                  )) {
            return false;
          }
          continue;
        }
        if (!sameSaid(before, after)) return false;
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

  /// The values that an `enum` or `const` of the schema at [node], which
  /// may not be read yet, lists or its keywords fix ([fixedValues]), and
  /// those of the schemas it applies to the same value: the ones it refers to
  /// and those of its `allOf`, `oneOf`, `anyOf`, `if`, `then`, `else` and
  /// `not`.
  /// Told from the document alone: its type may list fewer.
  Set<Object?> _mentioned(Node node) {
    final values = <Object?>{};
    final seen = <String>{};
    void visit(Node node) {
      final here = document.enter(node);
      final m = here.map;
      if (m == null || !seen.add(here.key)) return;
      for (final target in document.targets(here)) {
        visit(target.node);
      }
      if (m.containsKey('const')) values.add(m['const']);
      if (m['enum'] case final List<Object?> listed) values.addAll(listed);
      final fixed = fixedValues(here, m, Kind.ofType(m['type']), _version);
      values.addAll([for (final (v, _) in fixed ?? const []) v]);
      for (final key in const ['allOf', 'oneOf', 'anyOf']) {
        _members(here, key).forEach(visit);
      }
      for (final key in const ['if', 'then', 'else', 'not']) {
        if (m.containsKey(key)) visit(here.child(key));
      }
    }

    visit(node);
    return values;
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
    if (property != null) {
      return _readNow(_schemasOf(property), () => propertyInfo(property));
    }
    final others = othersAt(o, key);
    return others == null
        ? null
        : _readNow(others, () => meetNodes(at, others));
  }

  /// The schemas [facet] is read by.
  static List<Node> _schemasOf(PropertyFacet facet) => [
    for (final part in facet.parts ?? [facet]) ...part.schemas,
  ];

  /// Whether the `if` of the schema at [c] (that at [node], or one its
  /// `allOf` lists in it) admits none of the values [met], what the schema
  /// at [node] admits, has. Values of the kinds the keywords of `if` say
  /// nothing of pass it; of the others, those it and the schema admit
  /// together, which it reads without keeping what it reads.
  bool _ifAdmitsNone(Node node, Node c, Info met) {
    final ifNode = c.child('if');
    return met.effectiveKinds & ~Kind.object & _listing.kindsAtMost(ifNode) ==
            0 &&
        speculate(() => admitsNone(meet(node, [met, analyze(ifNode)])));
  }

  /// Whether [first], the values an `if` admits, are apart from those it does
  /// not ([refuted]): not where a part of the `if` is ignored, whose values
  /// are on both sides.
  bool _apartOf(Info first, ValueSet refuted) {
    final both = restrict(first, refuted);
    return both != null && admitsNone(both);
  }

  /// Whether [info] admits no value, as far as its keywords tell: it is no
  /// kind; it is a union, each member of which admits none; or it is objects
  /// only, and a key they require, but one that [omits] says is not there,
  /// admits none. Without [omits], as while schemas are read, the value of a
  /// key is only asked whether it is of no kind: one read further may reach a
  /// schema being read, and what is told would depend on which is read first.
  bool admitsNone(
    Info info, {
    bool Function(ObjectFacet object, String key, Info value)? omits,
  }) {
    // Whether each value read on the way admits none, by its schema: one
    // reached again inside itself may admit one.
    final known = <String, bool>{};
    late final bool Function(ObjectFacet object) keysNone;
    bool none(Info info) {
      if (info.isNever) return true;
      if (info.union case final union?) {
        return union.variants.every((v) => none(v.info));
      }
      final object = info.object;
      return object != null &&
          info.effectiveKinds == Kind.object &&
          info.literals == null &&
          keysNone(object);
    }

    keysNone = (object) => object.required.any((key) {
      final property = object.properties[key];
      if (property == null) return false;
      final value = _readNow(
        _schemasOf(property),
        () => propertyInfo(property),
      );
      if (value == null) return false;
      if (omits == null) return value.isNever;
      if (omits(object, key, value)) return false;
      final id = identity(value);
      if (known[id] case final known?) return known;
      known[id] = false;
      return known[id] = none(value);
    });
    return none(info);
  }

  /// Whether [object] admits no object, as far as its keys tell: a key it
  /// requires admits no value (one that cannot be read yet may admit one).
  bool _keysAdmitNone(ObjectFacet object) => object.required.any((key) {
    final property = object.properties[key];
    if (property == null) return false;
    final value = _readNow(_schemasOf(property), () => propertyInfo(property));
    return value != null && value.isNever;
  });

  // `not`: the values it leaves where a Dart type says them, the values it
  // lists left out, and the `not` a schema ignores alone ([Ignored.nots])
  // applied where it is read with more.

  /// Keeps that the `not` of the schema at [node] is ignored there, and warns
  /// of it: that it is as a whole, or for the values at [values].
  void _notIgnored(Node node, [List<Node>? values]) {
    final said = [
      if (values == null)
        Diagnostic(childAt(node, 'not'), _notIgnoredMessage)
      else
        for (final v in values) Diagnostic(v.at, _notIgnoredForValue),
    ];
    _ignore(
      node,
      (ignored) => ignored.copyWith(ownNot: said),
      undo: (ignored, before) => ignored.copyWith(ownNot: before.ownNot),
    );
    _stillIgnored('not ${node.key}', node, node);
  }

  /// [result], what the schemas at [nodes] admit together, with the `not` of
  /// the schema at [c] (one they are read with, which ignores it alone)
  /// applied: the values it lists left out, or what it leaves kept
  /// ([restrict]), [result] itself where that is all of it; `null` where a
  /// Dart type says neither of [result].
  Info? _applyNot(List<Node> nodes, Info result, Node c) {
    final values = _acceptance.notValues(c);
    if (values != null) {
      final staying = <int>{};
      final left = _leaveOut(
        result,
        [for (final (v, _) in values) v],
        staying,
        <int>{},
        emptyOnly: nodes.any(_emptyOnly),
      );
      return staying.isEmpty ? left : null;
    }
    final left = refuter.refuted(c.child('not'), [c, ...nodes]);
    if (left == null) return _notListed(result, c);
    final kept = _apply(c, () => restrict(result, left));
    return identical(kept, result) ? result : kept?.copyWith(constraint: true);
  }

  /// Whether the strings the schema at [node] admits are the empty one alone.
  bool _emptyOnly(Node node) {
    final m = node.map ?? const <String, Object?>{};
    return countOf(m['maxLength']) == 0 && admitting(m, _version)('');
  }

  /// [result] without the values it lists that the `not` of the schema at
  /// [c] rejects, where it decides each ([Acceptance.acceptsAt]); `null` where
  /// it lists none or one is not decided.
  Info? _notListed(Info result, Node c) {
    final listed = result.literals;
    if (listed == null) return null;
    final notNode = c.child('not');
    final admits = [for (final v in listed) _acceptance.acceptsAt(notNode, v)];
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
  /// type says them of it ([_applyNot]); the warnings that it ignores them
  /// are taken back. Those left, and its own where it ignores it, are kept
  /// for a schema it is read with.
  Info _readIgnoredNots(Node node, Info result, List<Node> nots) {
    final left = <Node>[];
    if (_ignoredBy(node).ownNot.isNotEmpty) {
      // Its own, decided on each value it lists.
      final listed = _notListed(result, node);
      if (listed == null) {
        left.add(node);
      } else {
        result = listed;
        _unwarn('not ${node.key}', node, [node]);
      }
    }
    for (final c in nots) {
      final applied = _applyNot([node], result, c);
      if (applied == null) {
        if (!left.any((n) => n.key == c.key)) left.add(c);
        continue;
      }
      result = applied;
      _unwarn('not ${c.key}', c, [node]);
    }
    if (left.isNotEmpty) {
      for (final c in left) {
        _stillIgnored('not ${c.key}', c, node);
      }
      _ignore(
        node,
        (ignored) => ignored.copyWith(nots: left),
        undo: (ignored, before) => ignored.copyWith(nots: before.nots),
      );
    }
    return result;
  }

  /// Takes back the warnings of the `not` or `if` of the schema at [c], known
  /// by [key] ([Ignored]), of [schemas], where a type made of them has it
  /// [applied], unless another ignores it, now or before.
  void _settleIgnored(
    String key,
    Node c,
    List<Node> schemas, {
    required bool applied,
  }) {
    if (_ignoredKept.contains(key)) return;
    if (applied) {
      final before = {..._diagnostics.warnings};
      _unwarn(key, c, schemas);
      final gone = before.difference({..._diagnostics.warnings});
      if (gone.isEmpty) return;
      _takenBack[key] = [...gone];
      return;
    }
    _ignoredKept.add(key);
    for (final d in _takenBack[key] ?? const <Diagnostic>[]) {
      _diagnostics.warn(d.at, d.message, by: c);
    }
  }

  /// [part], a part of the `if` / `then` / `else` of a schema met with
  /// what the schema at [node] admits, with the nots [read] (the `if` and
  /// `then` it meets, or the `else`) ignore alone, which [part] may say
  /// ([_readIgnoredNots]).
  Info _withPartNots(Node node, Info part, List<Node> read, _Sides sides) {
    for (final c in [for (final r in read) ..._ignoredBy(r).nots]) {
      final applied = _applyNot([node], part, c);
      if (applied == null) {
        sides.left['not ${c.key}'] = c;
        continue;
      }
      part = applied;
      sides.nots[c.key] = c;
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
      final own = info;
      final restricted = _apply(node, () => restrict(own, left));
      if (restricted != null) return restricted.copyWith(constraint: true);
      // The numbers but the integers no Dart type says: they stay, and what
      // else it leaves out does not.
      info = _apply(node, () => _kept(own, left)).copyWith(constraint: true);
    }
    if (_acceptance.notValues(node) != null || _twiceNot(node) != null) {
      return info;
    }
    _notIgnored(node);
    return _withoutWhole(info, notNode);
  }

  /// [info] without the kinds the `not` at [notNode] rejects every value of,
  /// where no Dart type says what else it leaves.
  Info _withoutWhole(Info info, Node notNode) {
    final whole = refuter.wholeKinds(notNode) & info.effectiveKinds;
    return whole == 0
        ? info
        : _kept(
            info,
            ValueSet(kinds: Kind.all & ~whole),
          ).copyWith(constraint: true);
  }

  /// The schema X of the schema at [node] whose `not` says `{ not: X }` and
  /// nothing else of the values it admits, which is met as an `allOf` member
  /// is; `null` for any other, and where [_not] or [_notValues] says what
  /// that leaves. So it is where X is a union, says something of objects or
  /// arrays, or ignores a part of it: what is inside it has annotations, and
  /// keys and items it evaluates, which are not of the schema.
  Node? _twiceNot(Node node) {
    final notNode = node.member('not');
    final m = notNode?.map;
    if (m == null) return null;
    final said = m.keys.where((k) => refuter.keywords.saysIn(m, k));
    if (said.length != 1 ||
        said.single != 'not' ||
        refuter.refuted(notNode!, [node]) != null ||
        _acceptance.notValues(node) != null) {
      return null;
    }
    final inner = document.enter(notNode).child('not');
    // What reading it warns of is said where it is met.
    final plain = speculate(() {
      final info = analyze(inner);
      return info.union == null &&
          info.object == null &&
          info.array == null &&
          _ignoredBy(inner).nots.isEmpty &&
          _ifsIgnoredBy(inner).isEmpty;
    });
    return plain ? inner : null;
  }

  /// [info], the schema at [node], without the values its `not` lists
  /// ([rejected], each with where it is: [Acceptance.notValues]): left out of
  /// the values it lists, of each member of a union. Where there is no
  /// list, Dart leaves out null, the booleans (`boolean` without `true` is
  /// `false`), the empty object or array where it is the one there is, and
  /// the empty string where its `maxLength: 0` leaves no other
  /// alone; the other values its kinds admit stay: with a warning on each
  /// where one is left out, else on the whole `not`. One no kind admits asks
  /// nothing.
  Info _notValues(Node node, Info info, List<(Object?, Node)> rejected) {
    final staying = <int>{};
    final removed = <int>{};
    final values = [for (final (v, _) in rejected) v];
    final result = _leaveOut(
      info,
      values,
      staying,
      removed,
      emptyOnly: _emptyOnly(node),
    );
    if (staying.isEmpty) return result;
    _notIgnored(
      node,
      removed.isEmpty ? null : [for (final i in staying) rejected[i].$2],
    );
    return result;
  }

  /// Whether two members of a `oneOf` that [union] is of admit [value], which
  /// that `oneOf` so rejects.
  bool _inTwo(UnionFacet union, Object? value) {
    final members = <String, Set<String>>{};
    for (final v in union.variants) {
      final list = memberPlace(v.member)?.list;
      if (list != null &&
          list.endsWith('/oneOf') &&
          _acceptance.acceptsAt(v.member, value) == true) {
        (members[list] ??= {}).add(v.member.key);
      }
    }
    return members.values.any((m) => m.length > 1);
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
      final stays = <int>{};
      final variants = [
        for (final v in union.variants)
          v.admitting(
            _leaveOut(v.info, rejected, stays, removed, emptyOnly: emptyOnly),
          ),
      ];
      staying.addAll(stays.where((i) => !_inTwo(union, rejected[i])));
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
      } else if (r is Map<String, Object?> &&
          r.isEmpty &&
          kinds & Kind.object != 0 &&
          _emptyObjectAlone(info)) {
        left &= ~Kind.object;
        removed.add(i);
      } else if (r is List<Object?> &&
          r.isEmpty &&
          kinds & Kind.array != 0 &&
          _emptyArrayAlone(info)) {
        left &= ~Kind.array;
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
      clearAlias: left | Kind.nul != kinds | Kind.nul,
    );
    if (other == null) return rest;
    // Of other kinds too (a schema of booleans alone lists both). The union
    // says what the schema says of itself.
    return unionInfo(
      info.node,
      [
        Variant(info.node, rest.copyWith(doc: Doc.none)),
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

  /// Whether the one object [info] admits is the empty one: also where it is
  /// closed to keys none has a value for, or `propertyNames` admits no key.
  bool _emptyObjectAlone(Info info) {
    final object = info.object;
    if (object == null || object.required.isNotEmpty) return false;
    bool never(String key) =>
        _neverHas(info, key) ||
        (_valueAt(object, key, info.node)?.isNever ?? false);
    return emptyObjectOnly(object) ||
        object.names.any((n) => analyze(n).isNever) ||
        (object.closed && object.allowed!.every(never));
  }

  /// Whether the one array [info] admits is the empty one: also where its
  /// first item admits no value.
  bool _emptyArrayAlone(Info info) {
    final array = info.array;
    if (array == null) return false;
    final first = array.prefix.isEmpty ? array.items : array.prefix.first;
    return emptyArrayOnly(array) ||
        (_readNow(first, () => meetNodes(info.node, first))?.isNever ?? false);
  }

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
        if (!e.isNever) kept.add(v.admitting(e));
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
      ).copyWith(
        meets: info.meets,
        // Of the type of a reference the keywords add nothing to ([_adds]).
        alias: kept.length == union.variants.length ? info.alias : null,
        // None where an unevaluatedItems says the type of items: the Dart type
        // may not (`List<Object?>`), which is noted.
        refs:
            union.variants.any(
              (v) =>
                  v.info.effectiveKinds & Kind.array != 0 &&
                  (v.info.array?.unevaluated?.isNotEmpty ?? false),
            )
            ? const []
            : info.refs,
      );
    }
    if (info.array case final array? when array.unevaluated != null) {
      info = _counted(
        info.copyWith(array: contains.evaluated(array), meets: info.meets),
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

  // `dependentRequired` and `dependentSchemas`.

  /// [info], what the schema [m] admits, without the keys its
  /// `dependentRequired` makes require a key no object has ([_neverHas]):
  /// no object has them either, nor, where one is required, is there an
  /// object.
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
  /// with each key: of each case of which keys are there, in order and those
  /// without a key first, a class of the objects without the keys it leaves
  /// out and with those it has as they ask (the keys listed, the schema
  /// met), in an anyOf; a case that requires a key it leaves out is none,
  /// and one whose objects another's are among by what the keys ask is left
  /// out (the first of those alike kept). A key every object has asks of
  /// every object ([_objectsAs]). A key asks nothing where no object has it
  /// ([_neverHas]), where every object has the keys it lists, and where its
  /// schema admits every object or says only what no Dart type says
  /// ([_asksNothingOf]). A key that makes the cases more than 1000 is not
  /// read, nor is any after it, with a note at each. The values of other
  /// kinds pass the keys: with them, a union of the classes and those values,
  /// which says its kinds where [info] does.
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
        if (names == null) base = _declaring(base, [at]);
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
        base = _objectsAs(node, base, at, present);
        continue;
      }
      if (2 << asking.length > 1000) {
        _diagnostics.info(
          at.at,
          '$keyword is ignored for this key: which keys are there makes more '
          'than 1000 cases',
        );
        if (names == null) base = _declaring(base, [at]);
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
    Variant part(Info whole, int kinds, Doc doc) => Variant(
      node,
      restrict(whole, ValueSet(kinds: kinds))!.copyWith(doc: doc),
    );
    return partsLeft(
      node,
      base,
      [
        part(meet(node, [base, cased]), Kind.object, base.objectsDoc),
        part(base, Kind.all & ~Kind.object, Doc.none),
      ],
      true,
      null,
      passes: !base.said,
    );
  }

  /// [info], what the schema at [node], no union, admits, with each of its
  /// objects as [asked], what the schema at [at] admits, says too. The values
  /// of other kinds, of which that asks nothing, are as they were: where
  /// [asked] says nothing of them ([_passes]), both are met; else [info] is
  /// kept with what the objects then are. That is its object facet, or, where
  /// they are a union (or values [asked] lists), its variants before one of
  /// the other kinds: one variant, where a reference names it.
  Info _objectsAs(Node node, Info info, Node at, Info asked) {
    const others = Kind.all & ~Kind.object;
    // Its annotations are of the objects, not of values of other kinds.
    final documented =
        info.effectiveKinds & others & ~Kind.nul != 0 && asked.doc.annotates;
    if (documented &&
        info.literals == null &&
        asked.union == null &&
        asked.literals == null) {
      final said = Doc(constraints: asked.doc.constraints);
      final met = _objectsAs(node, info, at, asked.copyWith(doc: said));
      return met.copyWith(
        objectsDoc: met.objectsDoc.orElse(asked.doc.withConstraints(const {})),
      );
    }
    if (!documented && _passes(at, asked, info.effectiveKinds & others)) {
      final met = meet(node, [info, asked]);
      return info.admitsNull && !met.admitsNull
          ? addNull(met).copyWith(refs: met.refs)
          : met;
    }
    final objects = meet(node, [
      restrict(info, ValueSet(kinds: Kind.object))!.copyWith(doc: Doc.none),
      asked,
    ]);
    final union = objects.union;
    final apart = objects.literals != null || objects.alias != null;
    // What names the objects alone documents them, not the values together.
    final named =
        documented || apart && (union != null || objects.literals != null);
    final whole = info.copyWith(
      doc: named ? info.doc : info.doc.orElse(objects.noted),
      readOnly: objects.readOnly,
      writeOnly: objects.writeOnly,
      clearAlias: true,
      refs: [?info.alias, ...info.refs, ?objects.alias, ...objects.refs],
    );
    if (info.literals != null || objects.isNever) {
      final left = [
        for (final v in info.literals ?? const <Object?>[])
          if (v is Map<String, Object?> && _mayAdmit(objects, v)) v,
      ];
      return restrict(whole, ValueSet(kinds: others, values: left))!;
    }
    if (union == null && !named) {
      return whole.copyWith(object: objects.object);
    }
    return partsLeft(
      node,
      whole,
      [
        if (named) Variant(at, objects) else ...union!.variants,
        Variant(
          node,
          restrict(info, ValueSet(kinds: others))!.copyWith(doc: Doc.none),
        ),
      ],
      named || union!.exactlyOne,
      named ? null : union!.discriminator,
      passes: !info.said,
    );
  }

  /// Whether [info], what the schema at [node] admits, says nothing of the
  /// values of [kinds], none of them objects; `null` is not looked at.
  bool _passes(Node node, Info info, int kinds) =>
      const [Kind.array, Kind.string, Kind.number, Kind.boolean].every((kind) {
        final of = kinds & kind;
        if (of == 0) return true;
        if (info.doc.constraints.keys.any((k) => Doc.kindOf(k) == kind)) {
          return false;
        }
        final union = info.union;
        if (union == null) {
          return !_adds(info, Info(node: node, kinds: of, said: true));
        }
        final variants = [
          for (final v in union.variants)
            if (v.info.effectiveKinds & of != 0) v,
        ];
        return variants.length == 1
            ? _passes(variants.single.member, variants.single.info, of)
            : _listing.admitsEveryOf(node, kind);
      });

  /// Whether the schema at [at], the `dependentSchemas` of [key], asks
  /// nothing of the objects [info] admits: none has the key, or it says
  /// only what no Dart type says or what none has ([boundsOnly]).
  bool _asksNothingOf(Info info, String key, Node at) =>
      _neverHas(info, key) ||
      boundsOnly(
            at,
            Kind.object,
            (k) => _kindsAt(info, k, at),
            binaryFormat: binaryFormat,
          ) !=
          null;

  /// The kinds the value of [key] is of in the objects [info] admits, read at
  /// [at]: none where none has it, and every one where that is not told.
  int _kindsAt(Info info, String key, Node at) => _neverHas(info, key)
      ? 0
      : _valueAt(info.object, key, at)?.effectiveKinds ?? Kind.all;

  // Schemas met: one schema admitting what all of them admit ([meet]), and
  // whether one adds anything to another ([_adds]).

  /// [parts] met: one schema admitting what all of them admit.
  Info meet(Node node, List<Info> parts) {
    final met = _meet(node, parts);
    var doc = Doc.none;
    for (final p in parts) {
      doc = doc.orElse(p.objectsDoc);
    }
    return doc.annotates ? met.copyWith(objectsDoc: doc) : met;
  }

  /// [meet], but for [Info.objectsDoc].
  Info _meet(Node node, List<Info> parts) {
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
    final first = parts.first.union != null;
    // A reference whose type the other parts add nothing to stays a reference
    // (without null where they leave it out), with what they say of its
    // values, which the schemas it is met with see.
    for (final p in constraining) {
      if (p.alias == null) continue;
      if (!constraining.every((q) => identical(q, p) || !_adds(q, p))) {
        continue;
      }
      // In their order: the schema's own first, whose unevaluatedItems is
      // left to what the others evaluate.
      final said = [
        for (final q in constraining)
          if (identical(q, p) ||
              q.meets != null ||
              q.alias?.key != p.alias!.key)
            q,
      ];
      return said.length == 1
          ? p.copyWith(
              node: node,
              doc: doc,
              readOnly: readOnly,
              writeOnly: writeOnly,
            )
          : _meetAll(
              node,
              said,
              doc,
              readOnly,
              writeOnly,
              first: first,
            ).copyWith(
              // What a member of the target says documents the target.
              doc: doc,
              readOnly: readOnly,
              writeOnly: writeOnly,
              alias: p.alias,
              refs: const [],
              meets: madeOf(said, (of) => of.join(' & ')),
            );
    }
    if (constraining.length == 1) {
      return constraining.single.copyWith(
        node: node,
        doc: doc,
        readOnly: readOnly,
        writeOnly: writeOnly,
      );
    }
    return _meetAll(node, constraining, doc, readOnly, writeOnly, first: first);
  }

  /// [constraining], several schemas that say more than annotations, met
  /// ([meet]), documented by [doc]. Where [first], the fields of a union's
  /// members come before those of the schemas it is met with.
  Info _meetAll(
    Node node,
    List<Info> constraining,
    Doc doc,
    bool readOnly,
    bool writeOnly, {
    required bool first,
  }) {
    // Those the others add something to: the lowering sees whether it is
    // something of the Dart type.
    final refs = <Node>[];
    for (final p in constraining) {
      for (final ref in [?p.alias, ...p.refs]) {
        if (!refs.any((r) => r.key == ref.key)) refs.add(ref);
      }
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
    // different keys, one that asks something of them is ignored (one that
    // admits every value asks nothing).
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
          by: node,
        );
      }
      base = base!.copyWith(
        object: base.object!.ignoringUnevaluated(),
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
            if (!_ofOthers(a, b))
              Variant(
                a.member,
                meet(a.member, [_apartFrom(a.info, b), _apartFrom(b.info, a)]),
                keys: a.keys,
                metWith: [
                  ...a.metWith,
                  for (final m in b.members)
                    if (!a.members.any((n) => n.$1.key == m.$1.key)) m,
                ],
              ),
      ];
    }
    // A union met first (what a schema admits, met with the parts of an
    // if / then / else or the classes of its dependent keys) keeps its
    // fields first; one beside the schema's own keywords, its last.
    final met = <Variant>[];
    for (final v in variants) {
      var info = v.info;
      if (base != null) {
        final both = meet(v.member, first ? [v.info, base] : [base, v.info]);
        if (_adds(base, v.info) || _restates(v.info, base)) {
          // Where that is of the type of a reference the member is met from,
          // it is declared as that.
          info = both.copyWith(
            refs: [...both.refs, ...v.info.refs],
            meets: both.meets,
          );
        } else {
          // Of the same type: declared as the member is, with what is beside
          // it for the schemas it is met with.
          info = both.copyWith(
            doc: v.info.doc,
            refs: v.info.refs,
            meets: v.info.meets,
          );
          if (v.info.object != null ||
              v.info.array != null ||
              v.info.union != null ||
              v.info.literals != null) {
            declaredAs[info] = declaredAs[v.info] ?? v.info;
          }
        }
      }
      if (!info.isNever) met.add(v.admitting(info));
    }
    // One member left is that member, the schema's, and may be of the type of
    // a reference it is met from.
    if (met.length == 1) {
      return met.single.info.copyWith(
        node: node,
        doc: doc.orElse(met.single.info.doc),
        readOnly: readOnly || met.single.info.readOnly,
        writeOnly: writeOnly || met.single.info.writeOnly,
        refs: [...refs, ...met.single.info.refs],
      );
    }
    return unionInfo(
      node,
      met,
      unions.every((u) => u.union!.exactlyOne),
      unions.map((u) => u.union!.discriminator).nonNulls.firstOrNull,
      doc: doc,
      readOnly: readOnly,
      writeOnly: writeOnly,
      passes: constraining.every((p) => !says(p)),
    ).copyWith(refs: refs);
  }

  /// Whether [a] and [b] are of two members of one `oneOf` or `anyOf`, which
  /// several of the schemas met reach, read in one scope: a value both admit
  /// is in neither of a `oneOf`, and is of one member of an `anyOf`, met with
  /// itself.
  bool _ofOthers(Variant a, Variant b) {
    return a.members.any((m) {
      final place = memberPlace(m.$1);
      return place != null &&
          b.members.any((n) {
            final other = memberPlace(n.$1);
            return other != null &&
                other.list == place.list &&
                other.position != place.position &&
                '${m.$1.scope}' == '${n.$1.scope}';
          });
    });
  }

  /// [info], which is met with [v], without the members of a union in it that
  /// are others of the union [v] is of a member of ([_ofOthers]).
  Info _apartFrom(Info info, Variant v) {
    final union = info.union;
    if (union == null) return info;
    var same = true;
    final left = <Variant>[];
    for (final x in union.variants) {
      final apart = _ofOthers(x, v) ? never(x.info) : _apartFrom(x.info, v);
      same = same && identical(apart, x.info);
      if (!apart.isNever) left.add(x.admitting(apart));
    }
    if (same) return info;
    return partsLeft(
      info.node,
      info,
      left,
      union.exactlyOne,
      union.discriminator,
      passes: union.passes,
    );
  }

  /// Whether [member], a union's written in the schema, is met with the
  /// properties [base], what is beside the union, declares: the fields are
  /// both's, in the order of [base] and documented by it too, also where it
  /// adds nothing to their types ([_adds]). A reference stays one, documented
  /// as its target is.
  bool _restates(Info member, Info base) =>
      member.alias == null &&
      member.effectiveKinds & Kind.object != 0 &&
      (base.object?.properties.isNotEmpty ?? false);

  /// Whether [base] says anything a Dart type says of the values [target]
  /// admits that [target] does not (but that they are not `null`).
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
    // Arrays the target lists that the base's lengths or `contains` leave out.
    if (ba != null &&
        tl != null &&
        tl.any((v) => !ba.counts(v) || contains.rejects(ba, v))) {
      return true;
    }
    if (ba != null &&
        kinds & Kind.array != 0 &&
        target.array == null &&
        tl != null) {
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
    } else if (ba != null && kinds & Kind.array != 0) {
      if (target.array == null && !ba.isEmpty) return true;
      if (ba.prefix.isNotEmpty || ba.closed) return true;
      final ta = endedArray(target.node, target.array ?? ArrayFacet());
      // Lengths that make the target's contains said ([_mergeArrays]), or may
      // leave the item that matches it one place.
      if (ba.maxItems != null && ta.unsaid.any(contains.once)) return true;
      if (ta.contains.isNotEmpty &&
          (ba.minItems != null || ba.maxItems != null)) {
        return true;
      }
      // And a contains that the target's makes said.
      if ((ta.closed || ta.maxItems != null) && ba.unsaid.any(contains.once)) {
        return true;
      }
      if (ta.typedLengths(ba.minItems, ba.maxItems) != ta.typedLengths()) {
        return true;
      }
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
          !ba.items.every(
            (s) => ta.items.any((t) => t.scopedKey == s.scopedKey),
          )) {
        return true;
      }
      // Keys schemas not read declare inside items, whose classes drop them.
      if (_addingItems(ta, ba.conditional, dropped: true).isNotEmpty) {
        return true;
      }
    }
    if (base.doubleFormat && !target.doubleFormat && kinds & Kind.number != 0) {
      return true;
    }
    if (base.binary && !target.binary && kinds & Kind.string != 0) return true;
    final bo = base.object;
    if (bo == null ||
        bo.isEmpty && bo.conditional.isEmpty ||
        kinds & Kind.object == 0) {
      return false;
    }
    final to = target.object;
    if (to == null) return true;
    if (!to.required.containsAll(bo.required)) return true;
    if (!to.forbidden.containsAll(bo.forbidden)) return true;
    if (bo.closed || bo.patterns.isNotEmpty || bo.names.isNotEmpty) {
      return true;
    }
    // Counts that say which of the target's keys are there.
    if (bo.minProperties != null || bo.maxProperties != null) {
      final met = mergeObjects(to, bo);
      final keys = {...to.properties.keys, ...to.required};
      final before = to.counted(keys, to.required);
      final after = met.counted(keys, met.required);
      if (after == null || before == null || !before.same(after)) return true;
    }
    // Other keys, of any value too, that a class of the target drops.
    if (bo.additional case final others?
        when others.isNotEmpty || !to.evaluatesAll) {
      return true;
    }
    // Keys schemas not read declare, that a class of the target drops.
    if (_adding(to, bo.conditional, dropped: true).isNotEmpty) return true;
    // An unevaluatedProperties types the keys the target does not evaluate,
    // where it does not evaluate every key: `false` closes the class.
    final bu = bo.unevaluated;
    if (bu != null && bu.isNotEmpty && !to.leavesNone(bu)) return true;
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
          if (tp.schemas.any((t) => t.scopedKey == s.scopedKey)) continue;
          final si = _readNow(const [], () => analyze(s));
          final ti = _readNow(const [], () => meetNodes(s, tp.schemas));
          // One that cannot be read yet ([_readNow]) may add anything.
          if (si == null || ti == null) return true;
          if (si.readOnly != ti.readOnly || si.writeOnly != ti.writeOnly) {
            return true;
          }
          // The null of a property's value is of the object's type.
          if (ti.admitsNull && !si.admitsNull) return true;
          if (_adds(si, ti)) return true;
          // What it ignores alone, which the target's value decides.
          final left = _withIgnored([s, ...tp.schemas], ti, (c, applied) {});
          if (!identical(left, ti)) return true;
        }
      }
      return false;
    } finally {
      _comparing.remove(pair);
    }
  }

  /// [array], that of the schema at [at], ended before the first position
  /// that admits no value, as its type is (one that cannot be read yet may
  /// admit one).
  ArrayFacet endedArray(Node at, ArrayFacet array) {
    final end = array.prefix.indexWhere(
      (p) => _readNow(p, () => meetNodes(at, p))?.isNever ?? false,
    );
    return end < 0 ? array : array.endedAt(end);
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
        object = object == null ? po : mergeObjects(object, po);
      }
      final pa = p.array;
      if (pa != null) {
        array = array == null ? pa : contains.ended(_mergeArrays(array, pa));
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
  /// beside a `contains` give, with more or fewer items matching a `contains`
  /// than it asks, or with an item its position does not admit; objects
  /// without a key it requires, with one it forbids or closes the object to
  /// or its `propertyNames` rejects, of more or fewer keys than it admits, or
  /// with a value its property, pattern or `additionalProperties` does not
  /// admit.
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
    if (!closed &&
        a.items.isNotEmpty &&
        b.items.isNotEmpty &&
        _meetNowhere(items)) {
      items = [];
      closed = true;
    }
    // Nor past a position whose schemas meet nowhere.
    var maxItems = atMost(a.maxItems, b.maxItems);
    for (var i = 0; i < prefix.length; i++) {
      if (prefix[i].length > 1 && _meetNowhere(prefix[i])) {
        maxItems = atMost(maxItems, i);
        break;
      }
    }
    final minItems = atLeast(a.minItems, b.minItems);
    var unsaid = ArrayFacet.joinNodes(a.unsaid, b.unsaid);
    var matched = [...a.contains, ...b.contains];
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
      matched = [...matched, ...unsaid.where(contains.once)];
      unsaid = [...unsaid.where((c) => !contains.once(c))];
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
      asked: [...a.asked, ...b.asked],
      said: {...a.said, ...b.said},
      anyOf: [...a.anyOf, ...b.anyOf],
      minItems: minItems,
      maxItems: maxItems,
      contains: matched,
      within: [...a.within, ...b.within],
      matchless: matchless,
      conditional: joinConditional(a.conditional, b.conditional),
    );
  }

  /// Whether [schemas], those two arrays met give an item, admit no value
  /// together. Of those being met already while the same schemas are read, as
  /// the items of two arrays of themselves are, that is not known yet: they
  /// may admit one.
  bool _meetNowhere(List<Node> schemas) {
    final keys = {for (final s in schemas) cacheKey(document.enter(s))};
    // A schema read inside is kept as it is read, so it asks for itself.
    final met = [
      for (final n in _reading) n.key,
      (keys.toList()..sort()).join(' & '),
    ].join(' ');
    if (!_meeting.add(met)) return false;
    try {
      return _readNow(
            const [],
            () => meetNodes(schemas.first, schemas),
          )?.isNever ??
          false;
    } finally {
      _meeting.remove(met);
    }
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
        if (!r.isNever) kept.add(v.admitting(r));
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
        constraint: true,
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
        asked: a.asked,
        said: a.said,
        anyOf: a.anyOf,
        minItems: lengths.min > (a.minItems ?? 0) ? lengths.min : a.minItems,
        maxItems: max == null
            ? most
            : (most == null || max < most ? max : most),
        contains: a.contains,
        within: a.within,
        matchless: a.matchless,
        conditional: a.conditional,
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
          : _readNow(_schemasOf(facet), () => propertyInfo(facet));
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
      evaluatesRest: object.evaluatesRest,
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
      conditional: object.conditional,
    );
  }

  /// Whether [info] may admit [value]: not one no Dart value holds
  /// ([inexact]), nor where its kinds or values leave it out, nor where it
  /// is an object or an array its facets do not admit ([_shapeAdmits]). A
  /// property or item whose schemas cannot be read yet ([_readNow]) may admit
  /// any value.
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
  /// requires, none it forbids or closes the object to or its
  /// `propertyNames` rejects, as many as its counts admit, and values its
  /// properties, patterns and `additionalProperties` may admit; with as many
  /// items as it admits, as many of them matching each `contains` as it asks,
  /// each one its position may admit. A value of another kind is.
  bool _shapeAdmits(Info info, Object? value) {
    final object = info.object;
    if (value is Map<String, Object?> && object != null) {
      if (!object.required.every(value.containsKey)) return false;
      if (object.forbidden.any(value.containsKey)) return false;
      if (value.length < (object.minProperties ?? 0)) return false;
      if (object.maxProperties case final max? when value.length > max) {
        return false;
      }
      if (object.names.any(
        (n) => value.keys.any((key) => _acceptance.acceptsAt(n, key) == false),
      )) {
        return false;
      }
      final allowed = object.allowed;
      for (final entry in value.entries) {
        final p = object.properties[entry.key];
        final Info? at;
        if (p != null) {
          at = _readNow(_schemasOf(p), () => propertyInfo(p));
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
          at = _readNow(others, () => meetNodes(others.first, others));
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
      if (contains.rejects(array, value)) return false;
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
        final at = _readNow(schemas, () => meetNodes(schemas.first, schemas));
        if (at != null && !_mayAdmit(at, value[i])) return false;
      }
    }
    return true;
  }
}

/// The location of member [token] of [node], as reported.
String childAt(Node node, String token) => node.child(token).at;

/// A schema read in [Analyzer.speculate].
final class const _Reading(
  /// What it admits.
  final Info info,

  /// How to make again each change reading it made, in order.
  final List<void Function()> made,

  /// Where it was read ([Analyzer._place]).
  final String place,
);

/// What reading the sides of an `if` / `then` / `else` applied and left, by
/// the key of the schema that has it. One applied on a side and left on
/// another is ignored still.
final class _Sides({
  /// Whether the `if`s that a schema of a side reads alone, and only in
  /// part, are read with the values of that side instead.
  final bool whole = false,
}) {
  /// The schemas whose `not` a side applies.
  final Map<String, Node> nots = {};

  /// The schemas whose `if` / `then` / `else` a side reads.
  final Map<String, Node> ifs = {};

  /// The schemas whose `not` or `if`, in a property the sides state, the
  /// values read with them decide, each of them where it is `true`
  /// ([Analyzer._decideInside]), by their keys ([Ignored]).
  final Map<String, (Node, bool)> inside = {};

  /// Those whose `not` or `if` a side leaves ignored.
  final Map<String, Node> left = {};

  /// Those whose `else` is read for every value.
  final Map<String, Node> everyValue = {};

  /// What the schemas of the sides, read whole, leave alone.
  final Map<String, Node> alone = {};

  /// Where [whole]: what each schema of a side admits but for the `if`s it
  /// reads alone, and those, by its key ([Analyzer._sideOf]).
  final Map<String, (Info, List<Node>)> apart = {};

  /// Whether, [whole], a side leaves an `if` that its schema reads alone.
  bool loses = false;

  /// What is ignored still, by what it is.
  Map<String, Node> get ignored => {
    ...left,
    for (final MapEntry(:key, :value) in everyValue.entries) 'else $key': value,
  };

  /// What [read] reads in [attempt], with what it applied and left kept here
  /// where it reads one; [whole], `null` too where that loses an `if`.
  Info? reading(
    Info? Function(Info? Function() body) attempt,
    Info? Function(_Sides own) read, {
    bool whole = false,
  }) {
    final own = _Sides(whole: whole);
    final info = attempt(() {
      final info = read(own);
      return own.loses ? null : info;
    });
    if (info != null) {
      nots.addAll(own.nots);
      ifs.addAll(own.ifs);
      left.addAll(own.left);
      everyValue.addAll(own.everyValue);
      alone.addAll(own.alone);
    }
    return info;
  }
}

/// Whether the schema at [c] is the schema at [node] or in it: not one a
/// reference reaches, whose own type is another.
bool _within(Node c, Node node) =>
    c.key == node.key || c.key.startsWith('${node.key}/');

const _notIgnoredMessage =
    'not is ignored: Dart has no type for what it leaves out';

const _notIgnoredForValue =
    'not is ignored for this value: Dart has no type that leaves it out';
