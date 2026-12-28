/// Stage 1 → Stage 2: Dart types and declarations for schemas.
library;

import '../diagnostics.dart';
import '../loader/document.dart';
import '../loader/pointer.dart';
import 'analyzer.dart';
import 'analyzer/one_of.dart';
import 'lowering/array_items.dart';
import 'lowering/names.dart';
import 'lowering/object_keys.dart';
import 'lowering/parts.dart';
import 'lowering/type_relations.dart';
import 'lowering/variants.dart';
import 'lowering/view.dart';
import 'lowering/view_differences.dart';
import 'name_allocator.dart';
import 'nominal_ir.dart';
import 'semantics_ir.dart';

export 'lowering/view.dart';

/// A place for the declaration of a named schema (or a schema `$ref`s
/// reach), filled while the schema is lowered.
final class _Slot(
  final TypeName Function() _name, {

  /// Whether the schema is named (a component, or in another file): one
  /// that is not a declaration is a typedef.
  required final bool named,

  /// Whether the schema admits `null`.
  required final bool nullable,

  /// Whether it only guards an unnamed schema against itself: lowered again
  /// inside itself, the schema refers to the declaration made for it, and
  /// a union shared by its members' types stays shared.
  final bool guard = false,
}) {
  /// The declaration's name.
  late final TypeName name = _name();

  /// The declaration made for it, once there is one.
  Decl? decl;

  /// Its type, once lowered.
  DartType? type;

  /// How many classes were having their members lowered where it began to
  /// be lowered: reached again inside more, it is reached through a class.
  int depth = 0;

  /// How many declarations were made where it began to be lowered: a class
  /// that holds its value is declared there, before the types made inside
  /// it.
  int position = 0;

  /// The declarations made where it began to be lowered that are of the
  /// schema it is reached in (see [Lowering._hinted]).
  Set<Decl> hinted = const {};

  /// What a schema that has no name is named after in the read view, once
  /// that has reached it ([reachedInRead]).
  TypeName? inRead;

  /// The schemas lowered in this one, as the read view has them, each with what
  /// it is named after here: while no read view is known to have this one, as
  /// one that is the same in both views is lowered so for the write view too.
  final List<(_Slot, TypeName)> _held = [];

  /// Notes that this one is named after [hint] where the read view reaches it,
  /// in [outer] (`null` for an operation): it has it if it has that.
  void reachedInRead(TypeName hint, _Slot? outer) {
    if (inRead != null) return;
    if (outer != null && !outer.named && outer.inRead == null) {
      outer._held.add((this, hint));
      return;
    }
    inRead = hint;
    for (final (slot, hint) in _held) {
      slot.reachedInRead(hint, this);
    }
  }

  /// What a schema that has no name is named after at its place in the schema it
  /// is written in, and the slot of that one, each time that has it there: a
  /// JSON Pointer or an `allOf` may reach it before. In [homes], where the view
  /// that has it is the one it is lowered in; else in [writeHomes].
  final List<(TypeName, _Slot)> homes = [];
  final List<(TypeName, _Slot)> writeHomes = [];

  /// The first of [homes], where the schemas it is in are at theirs too, up to
  /// a named one: else its name could be after one named after it. Where no
  /// read view has it ([inRead]), the first of those or of [writeHomes] whose
  /// schemas are at any of theirs.
  late final TypeName? place =
      _home ??
      (inRead != null
          ? null
          : [...homes, ...writeHomes]
                .where((home) => home.$2.named || home.$2.place != null)
                .firstOrNull
                ?.$1);

  late final TypeName? _home = homes
      .where((home) => home.$2.named || home.$2._home != null)
      .firstOrNull
      ?.$1;

  /// While a union is lowered for it: makes the typedef a variant that
  /// refers to it refers to, which names the union's declaration, or the
  /// one type the union is.
  AliasDecl Function()? union;

  /// The list or map it is, where it is one: lowered in it, as its type is not
  /// known yet ([Lowering._listed]).
  DartType Function()? list;

  /// Whether [list] is of a map.
  bool isMap = false;
}

/// What the uses of a shared union have in common: equal, they are of one
/// declaration.
final class _Shared(
  /// The types of its members.
  final List<DartType> types,

  /// The view it is in.
  final View view, {

  /// `oneOf` rather than `anyOf`.
  required final bool exactlyOne,
}) {
  @override
  bool operator ==(Object other) =>
      other is _Shared &&
      other.view == view &&
      other.exactlyOne == exactlyOne &&
      other.types.length == types.length &&
      Iterable<int>.generate(types.length)
          .every((i) => other.types[i] == types[i]);

  @override
  int get hashCode => Object.hash(view, exactlyOne, Object.hashAll(types));
}

/// Lowers schemas to Dart types, declaring classes, enums, unions and
/// typedefs.
final class Lowering {
  /// Creates a lowering, whose fields take no name of [reservedFields].
  new(this.analyzer, this.types, {this.reservedFields = reservedMembers})
    : _apart = false,
      _withoutFields = false,
      _comparing = false,
      _refAt = {},
      _toCompare = {},
      _memberOf = Expando(),
      _saying = {},
      _views = ViewDifferences(analyzer, ObjectKeys(analyzer));

  /// A lowering of [real]'s schemas apart from it, for [_likeAt], [_says] and
  /// [_whole]: with its names, and none of its declarations.
  new _apart(
    Lowering real, {
    this._withoutFields = false,
    this._comparing = false,
  }) : analyzer = real.analyzer,
       types = NameAllocator(),
       reservedFields = real.reservedFields,
       _apart = true,
       _refAt = real._refAt,
       _toCompare = real._toCompare,
       _memberOf = real._memberOf,
       // What it lowers for a comparison is no part of what [real] asks.
       _saying = _withoutFields ? real._saying : {},
       _views = real._views.copy() {
    _names.addAll(real._names);
    _namedNodes.addAll(real._namedNodes);
    _inputNames.addAll(real._inputNames);
    _docs.addAll(real._docs);
  }

  /// Lowers apart, whole, the classes and tuples a union compares while they are
  /// half made ([_unionOf]).
  late final Lowering _whole = Lowering._apart(this, comparing: true);

  /// The keys of objects.
  late final ObjectKeys _keys = ObjectKeys(analyzer);

  /// The items of arrays.
  late final ArrayItems _items = ArrayItems(analyzer);

  /// Which parts of a multipart body are bytes.
  late final Parts _multipart = Parts(analyzer, _keys);

  /// The members of unions.
  late final Variants _variants = Variants(analyzer, _keys);

  /// Which schemas differ by view, which [Lowering._apart] copies.
  final ViewDifferences _views;

  /// Whether it lowers apart ([Lowering._apart]): the schemas a schema is
  /// in are not lowered first, as no name it makes is kept.
  final bool _apart;

  /// Whether the classes it declares are left without their fields.
  final bool _withoutFields;

  /// Whether it is the [_whole] of another: a union in it compares none that is
  /// half made.
  final bool _comparing;

  /// Which reference each schema that meets some is ([_sameRef]), by [_keyOf]
  /// and view: its position in [Info.refs], or their number where it is none.
  final Map<String, int> _refAt;

  /// The schemas to compare ([_compare]), each with the view it is lowered
  /// in, by their keys in [_refAt].
  final Map<String, (Info, View)> _toCompare;

  /// The union each [Info] lowered as a member of one is of, and which of its
  /// members it is: several may be made of one schema (its kinds, the sides
  /// of its `if`).
  final Expando<(Info, int)> _memberOf;

  /// What [_says] is asking, as keys.
  final Set<String> _saying;

  /// The analyzer.
  final Analyzer analyzer;

  /// Type names.
  final NameAllocator types;

  /// The names a field gets `$` after.
  final Set<String> reservedFields;

  /// The declarations, in the order they are made.
  final List<Decl> decls = [];

  Document get _document => analyzer.document;

  Diagnostics get _diagnostics => analyzer.document.diagnostics;

  final Map<String, _Slot> _slots = {};

  /// Names of named schemas, by node key.
  final Map<String, TypeName> _names = {};

  /// Names of the write views of named schemas, by node key.
  final Map<String, TypeName> _inputNames = {};

  /// The names asked for ([ask]), in that order.
  final List<TypeName> _asked = [];

  /// Those that are taken: the names of schemas in other files and, once all
  /// is lowered, of what is declared ([reached]).
  final Set<TypeName> _taken = Set.identity();

  /// What is declared, once all is lowered ([reached]).
  final Set<Decl> _declared = Set.identity();

  /// The unions named after their members.
  final Map<_Shared, UnionDecl> _shared = {};

  /// The `oneOf` unions, which are warned of once all is lowered
  /// ([reached]): the warning that decoding does not tell two of the variants
  /// apart names them.
  final List<UnionDecl> _oneOfs = [];

  /// The classes and unions whose members are being lowered, innermost
  /// last: whether each is a union.
  final List<bool> _classes = [];

  /// What is declared so far by a name that follows the hint the schema
  /// being lowered was given: not what is of a schema with a name of its
  /// own, nor a union named after its members.
  Set<Decl> _hinted = Set.identity();

  /// The schema (its key) each declaration was made for, and the view, where
  /// that has no name of its own.
  final Map<Decl, (String, View)> _madeFor = Map.identity();

  /// The schema each typedef is of, once its type is known.
  final Map<Decl, Node> _typedefOf = Map.identity();

  /// What each typedef is made for, one that a schema reached inside itself has
  /// ([_again]) among them, and the schema.
  final Map<AliasDecl, (_Slot, Node)> _making = Map.identity();

  /// What [_hinted] was for each union (its schema's key), once its members
  /// were lowered, in each view it was.
  final Map<String, Set<Decl>> _madeIn = {};

  /// The members left out (their schemas' keys) whose constraints each class
  /// made for another member has been noted with ([noteBoth]).
  final Map<Decl, Set<String>> _notedWith = Map.identity();

  /// What notes the constraints of members left out for a class that was half
  /// made then, once all is lowered ([reached]).
  final List<void Function()> _toNote = [];

  /// Docs of named schemas, by node key, where what names them documents
  /// them: a component that is only a `$ref` to them.
  final Map<String, Doc> _docs = {};

  /// Names [node] [name]: it is declared under that name, documented by
  /// [doc] where it is given, and by its own annotations where that lacks
  /// them.
  void name(Node node, String name, {Doc? doc}) {
    _names[node.key] = TypeName.of(name);
    _namedNodes[node.key] = node;
    if (doc != null) _docs[node.key] = doc;
  }

  /// The named schemas, by node key.
  final Map<String, Node> _namedNodes = {};

  /// Names the write view of [node].
  void nameInput(Node node, String name) =>
      _inputNames[node.key] = TypeName.of(name);

  /// Whether [node] is named.
  bool isNamed(Node node) => _names.containsKey(node.key);

  /// The types, once all is lowered, of the schemas lowered by themselves
  /// (named, in another file, or inside one) that each of [untyped], which
  /// types nothing, is, refers to or holds: in its view where they differ by
  /// it.
  List<DartType> typesIn(Iterable<(Node, View)> untyped) {
    // Those inside a schema are lowered once for each scope they are in.
    final made = <(String, View), List<DartType>>{};
    for (final MapEntry(key: decl, value: at) in _madeFor.entries) {
      (made[at] ??= []).add(RefType(decl));
    }
    List<DartType>? inView(Node n, View view) =>
        switch (_slots['${n.key}|${view.name}']?.type) {
          final type? => [type],
          null => made[(n.key, view)],
        };
    List<DartType>? of(Node n, View view) =>
        inView(n, view) ?? inView(n, View.read);
    return [
      for (final (node, view) in untyped)
        for (final n in analyzer.declaredIn(node, (n) => of(n, view) != null))
          ...of(n, view)!,
    ];
  }

  /// The [decls] that the named schemas' declarations and the types [used]
  /// reach, in order, once all is lowered: one made for a schema whose type
  /// was then left out (a tuple's item, where the list is `List<Object?>`; a
  /// union's member another admits whole) is not declared, takes no name and
  /// is warned of nothing. Those declared have their names, and each union
  /// knows whether decoding it keeps what it has decoded, which all the types
  /// it reaches tell.
  List<Decl> reached(Iterable<DartType> used) {
    for (final note in _toNote) {
      note();
    }
    final reached = declsReached(
      [
        for (final slot in _slots.values)
          if (slot.named) ?slot.decl,
      ],
      used,
      decls,
    );
    _declared.addAll(reached);
    reached.whereType<UnionDecl>().forEach(_unwrap);
    for (final union in reached.whereType<UnionDecl>()) {
      union.keepsDecoded = holdsItselfTwice(union);
    }
    _taken.addAll([
      for (final decl in reached) ...[
        decl.typeName,
        if (decl is UnionDecl)
          for (final v in decl.variants) ?v.wrapper,
      ],
    ]);
    for (final name in _asked) {
      if (_taken.contains(name)) name.give();
    }
    for (final union in _oneOfs) {
      if (_declared.contains(union)) _variants.warnAlike(union.variants);
    }
    return reached;
  }

  /// Makes each variant of [union] that holds a value of another union, which
  /// was being lowered when the variant was made, that union itself, or the
  /// class, tuple's class or enum the one member it was left with is, as it is
  /// where that was lowered before. (That is no variant of itself: a schema that
  /// reaches itself with no list, map or object between is an error.) Two that
  /// are one type then are one variant.
  void _unwrap(UnionDecl union) {
    bool named(VariantDecl v) =>
        !v.type.nullable &&
        switch (v.type) {
          RefType(decl: AliasDecl(:final instead)) => unionsOf(instead) != null,
          _ => false,
        };
    if (!union.variants.any(named)) return;
    final variants = <VariantDecl>[];
    for (final v in union.variants) {
      final decl = switch (v.type) {
        RefType(nullable: false, decl: AliasDecl(:final instead)) => instead,
        RefType(:final decl) when v.direct => decl,
        _ => null,
      };
      final unions = unionsOf(decl);
      if (unions == null) {
        variants.add(v);
        continue;
      }
      if (!unions.contains(union)) unions.add(union);
      final same = variants.indexWhere(
        (o) => o.direct && (o.type as RefType).decl == decl,
      );
      if (same < 0) {
        variants.add(_asItself(v, decl!));
      } else {
        variants[same] = _asItself(variants[same], decl!, also: v);
      }
    }
    union.variants.setAll(0, variants);
    union.variants.length = variants.length;
    _reshape(union);
  }

  /// Reads again what decoding [union] checks of the classes that are its
  /// variants, and so of the unions it is a variant of.
  void _reshape(UnionDecl union) {
    for (final (i, v) in union.variants.indexed) {
      if (v.direct) {
        union.variants[i] = _asItself(v, (v.type as RefType).decl);
      }
    }
    union.decodeOrder = bySpecificity(union.variants);
    union.unions.forEach(_reshape);
  }

  /// The variant [v] as its declaration [decl] itself, for the values of the
  /// discriminator that name it or [also].
  static VariantDecl _asItself(VariantDecl v, Decl decl, {VariantDecl? also}) =>
      VariantDecl(
        wrapper: null,
        type: RefType(decl),
        shape: switch (decl) {
          UnionDecl(:final variants) => commonShape([
            for (final w in variants) w.shape,
          ]),
          ClassDecl(:final shape) => shape,
          _ => v.shape,
        },
        at: v.at,
        discriminatorValues: [
          ...v.discriminatorValues,
          ...?also?.discriminatorValues,
        ],
        discriminatorDefault:
            v.discriminatorDefault || (also?.discriminatorDefault ?? false),
      );

  /// A name for a declaration: what [hint] says, or that with a number where
  /// it is taken by one asked for before. It is given once all is lowered
  /// ([reached]). What is then not declared takes none: what is inside it is
  /// named after [hint].
  TypeName ask(TypeName hint) {
    late final TypeName name;
    name = TypeName(
      () => _taken.contains(name) ? types.allocate(hint.text) : hint.text,
      ofOperation: () => hint.ofOperation,
    );
    _asked.add(name);
    return name;
  }

  /// Declares [decl], whose name follows the hint its schema was given:
  /// after the others, or at [position].
  void _declare(Decl decl, [int? position]) {
    decls.insert(position ?? decls.length, decl);
    _hinted.add(decl);
  }

  /// The type of the named schema [node] in [view].
  DartType named(Node node, View view) =>
      _viaTarget(node, view, _names[node.key]!);

  /// The declarations of named schemas (components, schemas in other files)
  /// that admit `null` too, which their uses say (`Pet?`).
  Set<Decl> get nullableNamed => Set.identity()
    ..addAll([
      for (final slot in _slots.values)
        if (slot.type case RefType(:final decl, nullable: true) when slot.named)
          decl,
    ]);

  /// Whether the schema at [node] is declared twice: what the API sends and
  /// what is sent to it differ, by a `readOnly` / `writeOnly` property in
  /// it or a schema it refers to.
  bool differs(Node node) => _views.differs(node);

  /// The type of [info], an operation's, in [view]; a declaration it needs is
  /// named after [hint].
  DartType lower(Info info, View view, String hint) =>
      _inline(info, view, TypeName.of(hint, ofOperation: true));

  /// The type of [info] in [view], a schema inside one being lowered.
  DartType _inline(Info info, View view, TypeName hint) =>
      _lower(info, view, hint, null);

  /// The type of a multipart body's schema in [view]: an object whose
  /// binary parts are bytes ([_lowerPart]), written out where it has some
  /// (also where it is a `$ref`, whose type has strings there); a union
  /// with a member that has some is written out with its members so.
  DartType lowerMultipart(Info info, View view, String hint) {
    final name = TypeName.of(hint, ofOperation: true);
    final target = info.alias == null
        ? info
        : analyzer.analyze(info.alias!).copyWith(clearAlias: true);
    final union = target.union;
    if (union != null &&
        union.variants.any((v) => _multipart.bodyHasBytes(v.info, view))) {
      _namedInside(info, view, name);
      return nullableAs(
        _unionOf(
          target,
          union.variants,
          exactlyOne: union.exactlyOne,
          discriminator: union.discriminator,
          view: view,
          hint: name,
          slot: null,
          lowerMember: _multipartObject,
        ),
        info.admitsNull,
      );
    }
    return _multipartObject(info, view, name);
  }

  /// Lowers the schema [info], a union to be written out with bytes in
  /// [view], refers to: its members without any are its own, named after it.
  /// One with no name of its own is declared where the union is written out.
  void _namedInside(Info info, View view, TypeName hint) {
    final target = info.alias;
    if (target == null) return;
    if (_names[target.key] == null &&
        target.file == _document.main &&
        _pointedName(target) == null) {
      _lowerOwner(target, view);
    } else {
      _viaTarget(target, view, hint);
    }
  }

  /// The type of [info], a multipart body that is an array (OpenAPI 3.2),
  /// in [view]: its items are its parts by position, binary content bytes
  /// ([_lowerPart]), written out where it has some.
  DartType lowerMultipartArray(Info info, View view, String hint) {
    final target = info.alias == null
        ? info
        : analyzer.analyze(info.alias!).copyWith(clearAlias: true);
    final array = target.array!;
    if (![
      for (var i = 0; i < array.prefix.length; i++)
        _items.item(target, array, array.prefix[i], i),
      if (array.items.isNotEmpty) _items.item(target, array, array.items, null),
    ].any(_multipart.isBinary)) {
      return lower(info, view, hint);
    }
    _parts = true;
    return nullableAs(
      _array(target, view, TypeName.of(hint, ofOperation: true), null),
      info.admitsNull,
    );
  }

  /// Whether the next [_array] lowers its items as parts ([_lowerPart]).
  bool _parts = false;

  /// The type of [info], a multipart body or a member of one, in [view], as
  /// [lowerMultipart] says of an object.
  DartType _multipartObject(Info info, View view, TypeName hint) {
    final target = info.alias == null
        ? info
        : analyzer.analyze(info.alias!).copyWith(clearAlias: true);
    if (target.object == null ||
        target.effectiveKinds & ~Kind.nul != Kind.object) {
      return _inline(info, view, hint);
    }
    final keys = _keys.inView(target, view);
    if (!_multipart.partsHaveBytes(target, keys)) {
      return _inline(info, view, hint);
    }
    if (keys.isEmpty) {
      return nullableAs(_map(target, view, hint, parts: true), info.admitsNull);
    }
    final decl = ClassDecl(ask(hint), target.noted, target.node.at);
    _declare(decl);
    _fields(decl, target, view, keys, bytes: true);
    return RefType(decl);
  }

  /// The type of [info], an item of a multipart body with an `itemSchema`
  /// (OpenAPI 3.2), one part, in [view] ([_lowerPart]).
  DartType lowerPart(Info info, View view, String hint) =>
      _lowerPart(info, view, TypeName.of(hint, ofOperation: true));

  /// Whether [info] is binary content (`format: binary` strings).
  bool isBinary(Info info) => _multipart.isBinary(info);

  /// The type of [p] as a part of a multipart body: bytes where it is binary
  /// content (what is sent in [View.write], what is received in
  /// [View.read]), a list of bytes for a list of it; a union with a member
  /// that has bytes is written out here with them. Any other part (an
  /// object part is JSON text) is as elsewhere.
  DartType _lowerPart(Info p, View view, TypeName hint) {
    final bytes = BytesType(
      nullable: p.admitsNull,
      received: view == View.read,
    );
    if (_multipart.isBinary(p)) return bytes;
    if (_multipart.isBinaryList(p)) {
      return ListType(bytes.nonNull, nullable: p.admitsNull);
    }
    final target = p.alias == null
        ? p
        : analyzer.analyze(p.alias!).copyWith(clearAlias: true);
    final union = target.union;
    if (union != null && _multipart.hasBytes(p)) {
      _namedInside(p, view, hint);
      return nullableAs(
        _unionOf(
          target,
          union.variants,
          exactlyOne: union.exactlyOne,
          discriminator: union.discriminator,
          view: view,
          hint: hint,
          slot: null,
          lowerMember: _lowerPart,
        ),
        p.admitsNull,
      );
    }
    return _inline(p, view, hint);
  }

  /// The type of [target].
  DartType _viaTarget(Node target, View view, TypeName hint) {
    _views.see(target);
    final v = view == View.write && differs(target) ? View.write : View.read;
    final key = '${target.key}|${v.name}';
    final namedName = _names[target.key];
    if (namedName == null && !_apart && !_slots.containsKey(key)) {
      _lowerOwner(target, v);
    }
    final analyzed = analyzer.analyze(target);
    // A named schema that is another is lowered after that one, which may
    // refer to it: its type is known there then.
    if (namedName != null && !_slots.containsKey(key)) {
      if (_isOther(analyzed) ?? _sameRef(analyzed, v) case final other?
          when _names.containsKey(other.key)) {
        _viaTarget(other, v, hint);
      }
    }
    final known = _slots[key];
    final doc = _docs[target.key];
    final info = doc == null
        ? analyzed
        : analyzed.copyWith(doc: doc.orElse(analyzed.doc));
    if (known != null) {
      if (view == View.read) known.reachedInRead(hint, _within?.$2);
      _placeDefined(known, target, hint, same: v == view);
      return _again(known, info, target.at);
    }
    // A schema in another file that no component names is named too.
    final hoisted = namedName == null && target.file != _document.main;
    late final _Slot slot;
    final reached = TypeName(
      () =>
          (slot.place ?? (hint.ofOperation ? hint : slot.inRead ?? hint)).text,
      ofOperation: () => slot.place == null && hint.ofOperation,
    );
    slot =
        _Slot(
            () {
              if (namedName == null && !hoisted) {
                return ask(
                  _viewName(v, target.key, _pointedName(target) ?? reached),
                );
              }
              final name = namedName ?? _hoistedName(target);
              if (v == View.read) return name;
              return _inputNames[target.key] ?? ask(name + 'Input');
            },
            named: namedName != null || hoisted,
            nullable: info.admitsNull,
            // One with no name is lowered as it is inline ([_own]).
            guard: namedName == null && !hoisted,
          )
          ..depth = _classes.length
          ..position = decls.length
          ..hinted = _hinted;
    _slots[key] = slot;
    if (view == View.read) slot.reachedInRead(hint, _within?.$2);
    _placeDefined(slot, target, hint, same: v == view);
    _hinted = Set.identity();
    // What is inside one a JSON Pointer reaches is named after it where it is
    // a declaration, or a list or map that reaches itself, else after where it
    // is reached. A pointer inside it may be the first: asked for with the
    // name.
    bool own() =>
        _pointedName(target) != null &&
        (switch (slot.decl) {
              null || AliasDecl(inlined: true) => false,
              _ => true,
            } ||
            analyzer.reachesItself(target));
    final inside = TypeName(
      () => (own() ? slot.name : reached).text,
      ofOperation: () => !own() && reached.ofOperation,
    );
    final within = _within;
    _within = (target.key, slot);
    // A schema that is another (a `$ref`, an `allOf` of one) is its type.
    final type = _lower(
      info.alias?.key == target.key ? info.copyWith(clearAlias: true) : info,
      v,
      slot.named ? slot.name : inside,
      slot,
    );
    _within = within;
    return _settleTarget(slot, info, type, target, v);
  }

  /// [written], a member's of the union at [union], with typedefs as the types
  /// they name ([spelledOut]), but those of [apart]. So are those of lists and
  /// maps whose types are not known yet: a JSON Pointer in one may reach the
  /// union first, which it does not hold. Those that hold it stay, but where
  /// [written] is of a class's field ([union] is `null`).
  DartType _listed(DartType written, Node? union, Set<AliasDecl> apart) {
    final type = spelledOut(written, apart);
    switch (type) {
      case ListType(:final item, :final nullable):
        return ListType(_listed(item, union, apart), nullable: nullable);
      case MapType(:final value, :final nullable):
        return MapType(_listed(value, union, apart), nullable: nullable);
      case RefType(decl: final AliasDecl alias, :final nullable)
          when !alias.settled:
        final (slot, node) = _making[alias] ?? (null, null);
        final list = slot?.list;
        if (list == null) return type;
        if (union != null &&
            !_throughClass(slot!) &&
            analyzer.reaches(node!, union)) {
          return type;
        }
        // One that is itself but for lists and maps is not read again.
        slot!.list = null;
        final listed = nullableAs(_listed(list(), union, apart), nullable);
        slot.list = list;
        return listed;
      default:
        return type;
    }
  }

  /// Whether [slot], whose type is not known yet, is reached through a class
  /// with no name of its own: it is no typedef then, and what is in it is known:
  /// that class.
  bool _throughClass(_Slot slot) =>
      !slot.named && slot.depth < _classes.length && !_classes[slot.depth];

  /// [type], a member's, as a member of any items or values holds it: a list or
  /// map with no name whose type is not known yet is no typedef, but a list or
  /// map of what is not known.
  DartType _unnamedList(DartType type) {
    if (type case RefType(decl: final AliasDecl alias) when !alias.settled) {
      final slot = _making[alias]?.$1;
      if (slot != null && !slot.named && slot.list != null) {
        return slot.isMap ? MapType(type) : ListType(type);
      }
    }
    return type;
  }

  /// [type], a list or map whose type is not known yet as that of what it is
  /// of: what is lowered in it is compared with others alike, whichever of them
  /// is lowered first.
  DartType _onceListed(DartType type) {
    if (type case RefType(decl: final AliasDecl alias, :final nullable)
        when !alias.settled) {
      final slot = _making[alias]?.$1;
      if (slot?.list case final list?) {
        slot!.list = null;
        final listed = nullableAs(list(), nullable);
        slot.list = list;
        return listed;
      }
    }
    return type;
  }

  /// [type], a member's, as unions are shared by it ([_Shared]): a list or map
  /// with no name as itself, also while its type is not known yet, where it is
  /// reached through a class.
  DartType _sharedAs(DartType type) => switch (type) {
    ListType(:final item, :final nullable) => ListType(
      _sharedAs(item),
      nullable: nullable,
    ),
    MapType(:final value, :final nullable) => MapType(
      _sharedAs(value),
      nullable: nullable,
    ),
    RefType(decl: AliasDecl(inlined: true, :final target), :final nullable) =>
      _sharedAs(nullableAs(target, nullable)),
    RefType(decl: final AliasDecl alias) when !alias.settled =>
      switch (_making[alias]?.$1) {
        final slot? when slot.list != null && _throughClass(slot) => _sharedAs(
          _onceListed(type),
        ),
        _ => type,
      },
    _ => type,
  };

  /// The schema that [info] is a reference to, but for `null`: itself, or
  /// each member of its union is one.
  Node? _isOther(Info info) {
    if (info.alias case final alias?) return alias;
    final others = {
      for (final v in info.union?.variants ?? const <Variant>[])
        if (v.info.effectiveKinds & ~Kind.nul != 0)
          _isOther(v.info)?.key: _isOther(v.info),
    };
    return others.length == 1 ? others.values.single : null;
  }

  /// [_settle] for the schema [target], lowered in [view] since [slot] was
  /// made. What is made for one with a name of its own, a named one or one a
  /// JSON Pointer reaches, and inside it, is not of the schema it is reached
  /// in.
  DartType _settleTarget(
    _Slot slot,
    Info info,
    DartType type,
    Node target,
    View view,
  ) {
    final settled = _settle(slot, info, type, target);
    final made = _hinted;
    _hinted = slot.hinted;
    final decl = slot.decl;
    if (decl == null || !slot.named && _pointedName(target) == null) {
      _hinted.addAll(made);
      if (decl != null) _madeFor[decl] = (target.key, view);
    }
    return settled;
  }

  /// What the declaration of the schema whose slots [key] keys is named after
  /// in [view]: for the write view, that of its read view, `Input` after it,
  /// where that is declared, be it later; else [hint]. A write view that is
  /// an operation's own is so where its read view is lowered before it only.
  TypeName _viewName(View view, String key, TypeName hint) {
    if (view == View.read) return hint;
    final read = '$key|${View.read.name}';
    final first = !_slots.containsKey(read);
    return TypeName(
      () => switch (_slots[read]?.decl) {
        _ when first && hint.ofOperation => hint.text,
        final decl? when _declared.contains(decl) => '${decl.name}Input',
        _ => hint.text,
      },
      ofOperation: () => first && hint.ofOperation,
    );
  }

  /// The name of [target], a schema in no named schema of this document,
  /// where a `$ref` reaches it by a JSON Pointer ([_pointerWord]).
  TypeName? _pointedName(Node target) {
    if (target.file != _document.main ||
        !analyzer.pointedAt.contains(target.key) ||
        _ownerOf(target) != null) {
      return null;
    }
    return TypeName.of(_pointerWord(target));
  }

  /// The word naming [target] by its pointer: the last token
  /// (`#/components/x-parts/Part` is `Part`) or, for a whole file, the file's
  /// name without its extension; but for a position of
  /// `prefixItems` or a member of a union, which is named as it is inside
  /// those. Not a member that is another schema there: met with what the
  /// union says beside its members, or without its `null` or what its `oneOf`
  /// leaves out as another member admits it. Nor one inside
  /// another member without a title, whose kinds, which would name that, are
  /// not read for this.
  String _pointerWord(Node target) {
    final file = target.file;
    final nodes = [Node(file, '#', file.root, file.base)];
    final tokens = [
      for (final t in target.pointer.split('/').skip(1)) unescapeToken(t),
    ];
    for (final token in tokens) {
      nodes.add(nodes.last.child(token));
    }
    // That of the schema the first [length] tokens lead to.
    String? word(int length) {
      if (length == 0) return pascalCase(fileWord(file));
      final token = tokens[length - 1];
      final index = int.tryParse(token);
      final list = length < 2 ? '' : tokens[length - 2];
      if (index == null ||
          !const {'oneOf', 'anyOf', 'prefixItems'}.contains(list)) {
        return pascalCase(token);
      }
      final around = word(length - 2);
      if (around == null) return null;
      if (list == 'prefixItems') return '${around}Item${index + 1}';
      final union = nodes[length - 2].map!;
      if (union.keys.any(
        (k) =>
            k != list &&
            k != 'type' &&
            analyzer.refuter.keywords.saysIn(union, k),
      )) {
        return null;
      }
      if (length < tokens.length) {
        final title = nodes[length].map?['title'];
        return title is String && words(title).isNotEmpty
            ? '$around${pascalCase(title)}'
            : null;
      }
      final info = analyzer.analyze(target);
      return info.admitsNull ||
              list == 'oneOf' && !_keptWhole(nodes[length - 2], target, info)
          ? null
          : '$around${variantHint(Variant(target, info), index)}';
    }

    return word(tokens.length) ?? pascalCase(tokens.last);
  }

  /// Whether the `oneOf` of the schema at [union] leaves its member at
  /// [member] all that [info], what it admits, does, in each view.
  bool _keptWhole(Node union, Node member, Info info) {
    final members = _variants.wholeKindsOut(analyzer.oneOfMembers(union));
    return View.values.every(
      (view) => _variants
          .exclusive(members, view)
          .any((v) => v.member.key == member.key && identical(v.info, info)),
    );
  }

  /// Names of schemas in other files that no component names, by node key.
  final Map<String, TypeName> _hoisted = {};

  /// Property keys in PascalCase, as the names of their types end.
  final Map<String, String> _keyWords = {};

  /// The name of [target], a schema in another file that no component
  /// names: the file's name without its extension (`Order.yaml` is
  /// `Order`), or the last token of the pointer into it (`common.json#/Error`
  /// is `Error`); a taken name gets a number. It takes its name also where
  /// only its write view, named after it, is declared.
  TypeName _hoistedName(Node target) => _hoisted.putIfAbsent(target.key, () {
    final name = ask(TypeName.of(_pointerWord(target)));
    _taken.add(name);
    return name;
  });

  /// The type of the schema of [known], reached again: its type, once
  /// lowered; while it is lowered, its declaration, the typedef made for the
  /// union lowered for it (which names what the union is), or a typedef
  /// made for it, which [_settle] makes a class that holds its value where
  /// the typedef would refer to itself.
  DartType _again(_Slot known, Info info, String at) {
    final type = known.type;
    if (type != null) return type;
    if (known.union case final union?) {
      return RefType(known.decl ??= union(), nullable: known.nullable);
    }
    final decl = known.decl;
    if (decl != null && decl is! AliasDecl) {
      return RefType(decl, nullable: known.nullable);
    }
    if (decl != null) return RefType(decl);
    final alias = known.decl = AliasDecl(known.name, info.noted, at);
    _making[alias] = (known, info.node);
    return RefType(alias);
  }

  /// Records [type], what [info] lowered through [slot] is, as the slot's
  /// type: the typedef made for it where there is one, or the class that
  /// holds its value where that typedef would refer to itself ([_hold]). A
  /// typedef is of the schema at [node].
  DartType _settle(_Slot slot, Info info, DartType type, Node node) {
    final decl = slot.decl;
    final (around, through) = decl == null || decl is AliasDecl
        ? _listedIn(type)
        : (null, const <AliasDecl>[]);
    // One with no name that holds one whose type is not known yet, and may be
    // held by it, is a typedef until that is.
    final pending =
        around != null &&
        !identical(around, slot) &&
        !slot.named &&
        analyzer.pointedAt.contains(node.key);
    if (decl is AliasDecl) {
      decl.target = type;
      _typedefOf[decl] = node;
      if (slot.named) {
        if (!decls.contains(decl)) _declare(decl);
        slot.type = RefType(decl, nullable: type.nullable);
      } else {
        decl.inlined = true;
        slot.type = pending ? RefType(decl, nullable: type.nullable) : type;
        _reshare(decl, type);
      }
      if (identical(around, slot)) {
        // Those that reach themselves so, as they were lowered, the innermost
        // first, but one that is another of them. Those with a name of their
        // own are classes, else all.
        final ring = [
          for (final alias in [...through.reversed, decl])
            if (alias.target is! RefType) alias,
        ];
        final named = ring.where((alias) {
          final (slot, node) = _making[alias]!;
          return slot.named || _pointedName(node) != null;
        }).toList();
        (named.isEmpty ? ring : named).forEach(_hold);
      }
    } else if (decl != null) {
      slot.type = type;
    } else if (pending) {
      final alias = AliasDecl(slot.name, info.noted, node.at)
        ..target = type
        ..inlined = true;
      _typedefOf[alias] = node;
      _making[alias] = (slot, node);
      slot.decl = alias;
      slot.type = RefType(alias, nullable: type.nullable);
    } else if (slot.named) {
      // A type that admits no value (but null) meets no constraint.
      final doc = type is NeverType
          ? info.noted.withConstraints(const {})
          : info.noted;
      final alias = AliasDecl(slot.name, doc, node.at)..target = type;
      _typedefOf[alias] = node;
      _making[alias] = (slot, node);
      slot.decl = alias;
      _declare(alias);
      slot.type = RefType(alias, nullable: type.nullable);
    } else {
      slot.type = type;
    }
    return slot.type!;
  }

  /// Has a class that holds its value declared for [alias], a typedef that
  /// refers to itself, before the types made inside it.
  void _hold(AliasDecl alias) {
    final (slot, node) = _making[alias]!;
    final type = alias.target;
    final holder = HolderDecl(
      slot.name,
      alias.doc,
      node.at,
      nullableAs(type, false),
    );
    alias
      ..inlined = false
      ..giveWayTo(holder);
    _reshare(alias, RefType(holder));
    decls
      ..remove(alias)
      ..insert(slot.position, holder);
    slot.decl = holder;
    slot.type = RefType(holder, nullable: type.nullable);
  }

  /// The schema whose type is not known yet that a value of [type] is of or
  /// holds through lists, maps and typedefs alone, with no class or union
  /// between, if any, and the typedefs it does through.
  (_Slot?, List<AliasDecl>) _listedIn(DartType type) {
    final through = <AliasDecl>[];
    var inner = type;
    while (true) {
      switch (inner) {
        case ListType(:final item):
          inner = item;
        case MapType(:final value):
          inner = value;
        case RefType(decl: final AliasDecl alias) when alias.settled:
          through.add(alias);
          inner = alias.target;
        case RefType(:final decl):
          return (_making[decl]?.$1, through);
        default:
          return (null, through);
      }
    }
  }

  /// Has the unions shared by [alias], made while its schema was lowered, be
  /// by [type], what that is.
  void _reshare(AliasDecl alias, DartType type) {
    for (final MapEntry(key: shared, value: union)
        in _shared.entries.toList()) {
      if (shared.types.any((t) => t is RefType && t.decl == alias)) {
        _shared[_Shared(
              [
                for (final t in shared.types)
                  t is RefType && t.decl == alias
                      ? nullableAs(type, t.nullable)
                      : t,
              ],
              shared.view,
              exactlyOne: shared.exactlyOne,
            )] =
            union;
      }
    }
  }

  /// Unnamed schemas being lowered, in each view: by [Info.meets] where
  /// they are several met, else by identity (`Analyzer.analyze` keeps one
  /// [Info] for each schema).
  final Map<String, _Slot> _openMeets = {};
  final Map<View, Map<Info, _Slot>> _openInfos = {
    View.read: Map.identity(),
    View.write: Map.identity(),
  };

  /// What is lowered apart ([Lowering._apart]) of the schemas in [_toCompare]
  /// that [Info.meets] tells, by their keys there. Each may yet be found to
  /// be one of its references, so it is lowered once, not at each place that
  /// has it.
  final Map<String, _Slot> _undecided = {};

  /// [info] lowered with a guard: reached again inside itself, it refers
  /// to the declaration made for it.
  DartType _guarded(Info info, View view, TypeName hint) {
    final origin = _origin[info] ?? declaredAs[info] ?? info;
    final meets = origin.meets?.key;
    // A schema as it reads itself (not several met into one, nor one read
    // in another's place) has one type wherever it is reached: inline, or
    // by a `$ref` to it. So has one that differs from it by the keys the same
    // schemas declare inside it.
    final own = meets == null ? origin : origin.meets!.declaring;
    if (own != null &&
        own.meets == null &&
        identical(analyzer.analyzed(own.node), own)) {
      final node = own.node;
      // The name is that of the schema as read from the document.
      final name = meets == null && !_document.rescoped(_document.enter(node))
          ? _names[node.key]
          : null;
      final type = name != null
          ? _viaTarget(node, view, name)
          : _own(own, info, view, hint, declaring: meets);
      return nullableAs(type, info.admitsNull);
    }
    final byMeets = '${view.name} $meets';
    final key = '${_keyOf(info)} ${view.name}';
    final open = _openInfos[view]!;
    final known = meets == null
        ? open[origin]
        : _openMeets[byMeets] ?? _undecided[key];
    if (known != null) {
      return nullableAs(_again(known, info, info.node.at), info.admitsNull);
    }
    final slot =
        _Slot(
            () => ask(hint),
            named: false,
            nullable: info.admitsNull,
            guard: true,
          )
          ..depth = _classes.length
          ..position = decls.length;
    if (meets == null) {
      open[origin] = slot;
    } else {
      _openMeets[byMeets] = slot;
    }
    final within = _within;
    // Several met at a property, say, that the one around declares.
    if (within != null && _isWrittenIn(info.node.key, within.$1, _heldIn)) {
      _place(slot, info.node, hint, same: true);
      _within = (info.node.key, slot);
    }
    try {
      return _settle(slot, info, _lower(info, view, hint, slot), info.node);
    } finally {
      _within = within;
      if (meets == null) {
        open.remove(origin);
      } else {
        _openMeets.remove(byMeets);
        if (_toCompare.containsKey(key)) _undecided[key] = slot;
      }
    }
  }

  /// The type of [info], the schema [origin] (or it without `null`), in
  /// [view]: lowered once in each view it differs in, under the slot a
  /// `$ref` to it reaches too ([_viaTarget]), and named where it is (see
  /// [_lowerOwner]), else after [hint] ([_viewName]). One that is the same in
  /// both views is named after where the read view has it, if it has, but what
  /// is an operation's own. With the keys that schemas not read declare inside
  /// it ([Meets.declaring]), it is known by [declaring].
  DartType _own(
    Info origin,
    Info info,
    View view,
    TypeName hint, {
    String? declaring,
  }) {
    final node = origin.node;
    _views.see(node);
    final v = view == View.write && differs(node) ? View.write : View.read;
    final cached = declaring ?? analyzer.cacheKey(_document.enter(node));
    final key = '$cached|${v.name}';
    if (!_apart && !_slots.containsKey(key)) {
      _lowerOwner(node, v);
      // The read view has no `writeOnly` property.
      if (v != view && !_slots.containsKey(key)) _lowerOwner(node, view);
    }
    final known = _slots[key];
    if (known != null) {
      if (view == View.read) known.reachedInRead(hint, _within?.$2);
      _place(known, node, hint, same: v == view);
      return _again(known, info, node.at);
    }
    late final _Slot slot;
    final name = TypeName(
      () =>
          (slot.place ?? (hint.ofOperation ? hint : slot.inRead ?? hint)).text,
      ofOperation: () => slot.place == null && v == view && hint.ofOperation,
    );
    slot =
        _Slot(
            () => ask(_viewName(v, cached, name)),
            named: false,
            nullable: info.admitsNull,
            guard: true,
          )
          ..depth = _classes.length
          ..position = decls.length;
    if (view == View.read) slot.reachedInRead(hint, _within?.$2);
    _place(slot, node, hint, same: v == view);
    _slots[key] = slot;
    final within = _within;
    _within = (node.key, slot);
    final type = _settle(slot, info, _lower(info, v, name, slot), node);
    _within = within;
    if (slot.decl case final decl?) _madeFor[decl] = (node.key, v);
    return type;
  }

  /// Lowers the named schema [node] is in, the nearest, in [view], where it
  /// has not begun to be: a schema in one is named where it is, after it
  /// (`Region/properties/country` is `RegionCountry`), wherever it is
  /// reached first.
  void _lowerOwner(Node node, View view) {
    final owner = _ownerOf(node);
    if (owner == null) return;
    final v = view == View.write && differs(owner) ? View.write : View.read;
    if (!_slots.containsKey('${owner.key}|${v.name}')) named(owner, v);
  }

  /// The schema being lowered, the innermost, by its key and slot: of several
  /// met, the first.
  (String, _Slot)? _within;

  /// Notes that [node], lowered through [slot], is where [hint] names it after,
  /// where it is written in [_within]: [same] says whether the view that has it
  /// there is the one it is lowered in. One that is the same in both views is
  /// named after the read view's.
  void _place(_Slot slot, Node node, TypeName hint, {required bool same}) {
    if (_within case (final around, final outer)
        when _isWrittenIn(node.key, around)) {
      (same ? slot.homes : slot.writeHomes).add((hint, outer));
    }
  }

  /// Notes that [target], lowered through [slot], is where [hint] names it after
  /// where it is in the `$defs` of a named schema and [_within] is that schema or
  /// one written in it, not in a `$defs` too: the `$ref` there is its place.
  void _placeDefined(
    _Slot slot,
    Node target,
    TypeName hint, {
    required bool same,
  }) {
    if (_within case (final around, final outer)
        when _definedIn.hasMatch(target.key) && !around.contains(r'/$defs/')) {
      final owner = _ownerOf(target)?.key;
      if (around == owner || around.startsWith('$owner/')) {
        (same ? slot.homes : slot.writeHomes).add((hint, outer));
      }
    }
  }

  static final _definedIn = RegExp(r'/\$defs/[^/]*$');

  /// Whether the schema [key] keys is written in the one [around] keys with no
  /// schema of another value between them: its property, say, or that of an
  /// `allOf` member of it.
  static bool _isWrittenIn(String key, String around, [RegExp? way]) =>
      key.startsWith('$around/') &&
      (way ?? _writtenIn).hasMatch(key.substring(around.length + 1));

  static final _writtenIn = RegExp('^(?:$_beside/)*(?:$_beside|$_value)\$');

  /// A schema of a value inside, not of the same one.
  static final _heldIn = RegExp('^(?:$_beside/)*$_value\$');

  static const _beside =
      r'(?:(?:allOf|anyOf|oneOf)/\d+|then|else|dependentSchemas/[^/]*)';
  static const _value =
      r'(?:prefixItems/\d+|items|contains|additionalProperties|'
      r'unevaluatedProperties|unevaluatedItems|'
      r'(?:properties|patternProperties)/[^/]*)';

  /// The nearest named schema [node] is in, if any.
  Node? _ownerOf(Node node) {
    var pointer = node.pointer;
    for (
      var cut = pointer.lastIndexOf('/');
      cut >= 0;
      cut = pointer.lastIndexOf('/')
    ) {
      pointer = pointer.substring(0, cut);
      final owner = _namedNodes[Node.keyOf(node.file, pointer)];
      if (owner != null) return owner;
    }
    return null;
  }

  /// Claims [slot] for a declaration named after [hint].
  TypeName _declName(_Slot? slot, TypeName hint) {
    if (slot != null && slot.decl == null) return slot.name;
    return ask(hint);
  }

  DartType _lower(Info info, View view, TypeName hint, _Slot? slot) {
    _items.warnUnsaid(info);
    // What is lowered apart is taken back, and is no type.
    if (!_apart) _settleIgnored(info, view);
    final alias = info.alias;
    if (alias != null) {
      if (!_apart && info.meets != null) _warnInside(info, view, {});
      final type = _viaTarget(alias, view, hint);
      return nullableAs(type, info.admitsNull);
    }
    if (info.isNever) return const NeverType();
    final ref = _sameRef(info, view);
    if (ref != null) {
      if (!_apart) {
        _items.warnMatched(info);
        if (!_isAny(info, view)) _keys.warnNamesOf(info);
        _warnInside(info, view, {});
      }
      final type = _viaTarget(ref, view, hint);
      return nullableAs(type, info.admitsNull);
    }
    if (slot == null &&
        (info.object != null ||
            info.array != null ||
            info.union != null ||
            info.literals != null)) {
      return _guarded(info, view, hint);
    }
    if (info.union != null) return _union(info, view, hint, slot);
    final nullable = info.admitsNull;
    final literals = info.literals;
    if (literals != null) {
      return _literals(info, literals, hint, slot);
    }
    final kinds = info.effectiveKinds & ~Kind.nul;
    if (kinds == 0) return const NeverType(nullable: true);
    final DartType type;
    switch (kinds) {
      case Kind.string:
        type = const PrimType(Prim.string);
      case Kind.integer:
        type = const PrimType(Prim.integer);
      case Kind.number:
      case Kind.fraction:
        type = PrimType(info.doubleFormat ? Prim.float : Prim.number);
      case Kind.boolean:
        type = const PrimType(Prim.boolean);
      case Kind.array:
        slot?.list = () => _array(info, view, hint, null);
        type = _array(info, view, hint, slot);
      case Kind.object:
        type = _object(info, view, hint, slot);
      default:
        if (_isAny(info, view)) {
          type = const AnyType(nullable: false);
        } else {
          type = _kindUnion(info, kinds, view, hint, slot);
        }
    }
    return nullable ? type.asNullable : type;
  }

  /// Warns of the `contains` and `propertyNames` no Dart type says in the
  /// values of the properties, items and other keys of [info] in [view],
  /// where [info] is of a reference's type, which does not lower them.
  /// [reached] has those warned of, which a recursive schema reaches again.
  void _warnInside(Info info, View view, Set<String> reached) {
    for (final v in info.union?.variants ?? const <Variant>[]) {
      _warnInside(v.info, view, reached);
    }
    if (info.literals != null) return;
    final kinds = info.effectiveKinds;
    final object = kinds & Kind.object == 0 ? null : info.object;
    final array = kinds & Kind.array == 0 ? null : info.array;
    final length = array?.maxItems;
    for (final value in [
      if (object != null) ...[
        for (final key in _keys.inView(info, view)) _valueAt(info, key),
        if (!object.closed)
          for (final schemas in _otherSchemas(object))
            analyzer.meetNodes(info.node, schemas),
      ],
      if (array != null) ...[
        for (final (i, schemas) in array.prefix.indexed)
          if (length == null || i < length)
            _items.item(info, array, schemas, i),
        if (!array.closed && (length == null || length > array.prefix.length))
          _items.item(info, array, array.items, null),
      ],
    ]) {
      if (!reached.add(analyzer.identity(value))) continue;
      _items.warnUnsaid(value);
      _items.warnMatched(value);
      if (!_isAny(value, view)) _keys.warnNamesOf(value);
      _warnInside(value, view, reached);
    }
  }

  /// Whether the type of [info], which is no union, in [view] is any value: it
  /// admits every kind, and says nothing of objects or arrays a Dart type
  /// says.
  bool _isAny(Info info, View view) =>
      info.effectiveKinds | Kind.nul == Kind.all &&
      info.union == null &&
      !_saysOfObjects(info, view) &&
      !_saysOfArrays(info, view);

  /// What a schema lowered apart is named after: the name is never read.
  static final TypeName _ownName = TypeName.of('Own');

  /// Whether [info] says of its objects what a map of any values does not:
  /// keys they have, lack or are closed to, or values at them (as what a
  /// `not` leaves does), or else where their type in [view], lowered apart
  /// ([Lowering._apart]), is not `Map<String, Object?>` (the keys
  /// `propertyNames` lists, the values `additionalProperties` gives).
  bool _saysOfObjects(Info info, View view) {
    final object = info.object;
    if (object == null) return false;
    if (object.properties.isNotEmpty ||
        object.required.isNotEmpty ||
        object.forbidden.isNotEmpty ||
        object.closed ||
        object.closedBeyondPatterns) {
      return true;
    }
    return _says(
      info,
      Kind.object,
      view,
      (lowering, objects) => lowering._object(objects, view, _ownName, null),
      const MapType(AnyType()),
    );
  }

  /// Whether [info] says of its arrays what a list of any items does not:
  /// the list type of its arrays in [view], lowered apart
  /// ([Lowering._apart]), is not `List<Object?>` (`Untyped`'s contains
  /// beside `unevaluatedItems: false` makes them lists of strings).
  bool _saysOfArrays(Info info, View view) {
    if (info.array == null) return false;
    return _says(
      info,
      Kind.array,
      view,
      (lowering, arrays) => lowering._array(arrays, view, _ownName, null),
      const ListType(AnyType()),
    );
  }

  /// Whether the type [lower] gives the values of [info] of [kind], lowered
  /// apart ([Lowering._apart]), with what that reads and says taken back, is
  /// not [any]. No class is, whatever its fields, which are not lowered.
  /// Asked again inside itself, it is: what [info] says of itself alone is
  /// nothing.
  bool _says(
    Info info,
    int kind,
    View view,
    DartType Function(Lowering lowering, Info values) lower,
    DartType any,
  ) {
    final key = '${analyzer.identity(info)} $kind ${view.name}';
    if (!_saying.add(key)) return false;
    try {
      return analyzer.speculate(() {
        final type = lower(
          Lowering._apart(this, withoutFields: true),
          info.copyWith(kinds: kind, said: true, doc: Doc.none),
        );
        return !sameType(type, any, {});
      });
    } finally {
      _saying.remove(key);
    }
  }

  /// The first of the references met into [info] ([Info.refs]) whose
  /// target's type is, in [view], [info]'s but for `null`: what the other
  /// parts add to it is nothing of that type, so [info] is that reference.
  /// `null` where there is none.
  Node? _sameRef(Info info, View view) {
    if (info.refs.isEmpty) return null;
    final key = '${_keyOf(info)} ${view.name}';
    if (!_refAt.containsKey(key)) {
      final comparing = _toCompare.isNotEmpty;
      _toCompare.remove(key);
      _toCompare[key] = (info, view);
      // Reached while another is compared, this one is compared first, and
      // then that one again.
      if (comparing) return null;
      _compare();
    }
    return info.refs.elementAtOrNull(_refAt[key]!);
  }

  /// Finds which of its references each schema in [_toCompare] is, and each
  /// that meets some and is reached from one of them ([_refAt]). The type of
  /// a schema depends on which references those it reaches are, so the last
  /// one reached is compared first. A schema that reaches itself is none of
  /// its references there until it is found to be one; then all are compared
  /// again, as more may be alike, or fewer.
  void _compare() {
    analyzer.speculate(() {
      final compared = <(String, Info, View)>[];
      while (_toCompare.isNotEmpty) {
        final MapEntry(:key, value: (info, view)) = _toCompare.entries.last;
        _refAt[key] = info.refs.length;
        final at = _likeAt(info, view);
        // It reached others, and is compared again after them.
        if (_toCompare.keys.last != key) continue;
        _refAt[key] = at;
        compared.add((key, info, view));
        _toCompare.remove(key);
      }
      // Each is taken for its first reference, so that those that are alike
      // only where the others are too are found. One that is not it moves on
      // to a later one, or to none, so that this ends.
      for (final (key, _, _) in compared) {
        _refAt[key] = 0;
      }
      final refuted = <String>{};
      bool found;
      do {
        found = false;
        for (final (key, info, view) in compared) {
          final like = _likeAt(info, view);
          if (like <= _refAt[key]!) continue;
          _refAt[key] = like;
          refuted.add(key);
          found = true;
        }
      } while (found);
      // One may have been refuted by what another was taken for, which was
      // refuted after it: it is that reference where all still hold with it.
      for (final (key, info, view) in compared) {
        if (!refuted.contains(key)) continue;
        final at = _refAt[key]!;
        final like = _likeAt(info, view);
        if (like == at) continue;
        _refAt[key] = like;
        if (compared.any((c) => _likeAt(c.$2, c.$3) > _refAt[c.$1]!)) {
          _refAt[key] = at;
        }
      }
    });
  }

  /// The position in [Info.refs] of the first reference whose target's type
  /// in [view] is the one the parts of [info] say, but for `null`; their
  /// number where there is none. All are lowered apart ([Lowering._apart]),
  /// with what that says taken back. Where [info] is typed wider than it says
  /// (a note at it: the rest of a list closed, its positions differ), it is
  /// where the note is: of a target only where that has its note too, or is
  /// a typedef of one that has.
  int _likeAt(Info info, View view) {
    final none = info.refs.length;
    final parts = info.copyWith(refs: const []);
    _memberOf[parts] = _memberOf[info];
    final apart = Lowering._apart(this);
    return _diagnostics.undone(keepIf: (_) => false, () {
      final own = apart._inline(parts, view, _ownName);
      bool noted(Node node) {
        if (_diagnostics.infos.any((d) => d.at == node.at)) return true;
        final named = analyzer.analyze(node);
        final next = named.alias ?? apart._sameRef(named, view);
        return next != null && noted(next);
      }

      final wider = _diagnostics.infos.any((d) => d.at == info.node.at);
      for (final (i, ref) in info.refs.indexed) {
        final target = apart._viaTarget(ref, view, _ownName);
        if (wider && !noted(ref)) continue;
        if (sameType(own.nonNull, target.nonNull, {})) return i;
      }
      return none;
    });
  }

  /// What tells [info] from other schemas: the schema it is
  /// (`Analyzer.identity`), or its place in the union it is lowered in
  /// ([_memberOf]).
  String _keyOf(Info info) => switch (_memberOf[info]) {
    (final union, final i) => '${_keyOf(union)} $i',
    null => analyzer.identity(info, inOrder: true),
  };

  DartType _array(Info info, View view, TypeName hint, _Slot? slot) {
    // A multipart body's items are parts; the items of those are not.
    final lower = _parts ? _lowerPart : _inline;
    _parts = false;
    var facet = info.array;
    if (facet == null) return const ListType(AnyType());
    if (facet.contains.isNotEmpty) {
      final matched = _items.matchedOne(info, facet);
      if (matched == null) return const NeverType();
      facet = matched;
    }
    final array = facet;
    DartType itemsType() =>
        array.items.isEmpty && array.within.isEmpty && array.anyOf.isEmpty
        ? const AnyType()
        : lower(
            _items.item(info, array, array.items, null),
            view,
            hint + 'Item',
          );
    // No item is past maxItems, nor at a position that admits no value:
    // prefixItems they end are cut there.
    final max = array.maxItems;
    var count = max != null && max < array.prefix.length
        ? max
        : array.prefix.length;
    var closed = array.closed || (max != null && max <= array.prefix.length);
    final infos = [
      for (var i = 0; i < count; i++)
        _items.item(info, array, array.prefix[i], i),
    ];
    final none = infos.indexWhere((i) => i.isNever);
    if (none >= 0) {
      count = none;
      closed = true;
    }
    if (closed && (array.minItems ?? 0) > count) return const NeverType();
    if (count == 0) {
      // Only the empty list, where no item is admitted.
      if (closed) return const ListType(NeverType());
      return ListType(itemsType());
    }
    final tuple = closed && (array.minItems ?? 0) >= count;
    // A tuple is a class of its items, not a record: a record's `==`
    // compares a list or map in it by identity.
    if (tuple) {
      final decl = TupleDecl(_declName(slot, hint), info.noted, info.node.at);
      if (slot != null && slot.decl == null) slot.decl = decl;
      _declare(decl);
      // Items are lowered with the class between them and any typedef.
      _classes.add(false);
      decl.open = true;
      try {
        for (var i = 0; i < count; i++) {
          decl.items.add(lower(infos[i], view, decl.inside('Item${i + 1}')));
        }
      } finally {
        decl.open = false;
        _classes.removeLast();
      }
      return RefType(decl);
    }
    final prefix = [
      for (var i = 0; i < count; i++)
        lower(infos[i], view, hint + 'Item${i + 1}'),
    ];
    final rest = closed ? null : itemsType();
    final all = [...prefix, ?rest];
    // A position whose type every other position's is part of types them.
    final listed = all.length == 1 ? all : [...all.map(_onceListed)];
    for (final (i, t) in listed.indexed) {
      if (listed.every((u) => admitsAll(t, u))) return ListType(all[i]);
    }
    _diagnostics.info(info.node.at, _differByPosition);
    return const ListType(AnyType());
  }

  static const _differByPosition =
      'a list whose items differ by position is List<Object?> where its '
      'length varies';

  DartType _object(Info info, View view, TypeName hint, _Slot? slot) {
    if (info.object == null) return _map(info, view, hint);
    // What a case of its counts is: it, with the keys the case says.
    final whole = info;
    // The keys its propertyNames admits: no others where it lists them.
    final named = _keys.named(info.object!);
    if (named == null) return const NeverType();
    if (!identical(named.object, info.object)) {
      info = info.copyWith(object: named.object);
    }
    final object = info.object!;
    var keys = [
      ..._keys.inView(info, view),
      for (final key in named.listed)
        if (!object.properties.containsKey(key) &&
            !object.required.contains(key) &&
            !object.forbidden.contains(key))
          key,
    ];
    // Which of the keys it has here its counts make required or leave out:
    // not those schemas that are not read declare, which it may have in any
    // case.
    final conditional = {
      for (final key in object.conditionalKeys)
        if (!object.properties.containsKey(key) &&
            !object.required.contains(key))
          key,
    };
    final own = [
      for (final k in keys)
        if (!conditional.contains(k)) k,
    ];
    final counts = object.counted(own, {
      for (final k in keys)
        if (object.required.contains(k)) k,
    });
    if (counts == null) return const NeverType();
    _keys.warnNames(object);
    for (final (keyword, at) in counts.unread) {
      _diagnostics.info(
        at.at,
        '$keyword is ignored: which keys are there makes more than 1000 '
        'cases',
      );
    }
    // Several cases: an anyOf of a class for each.
    if (counts.cases.length > 1) {
      return _unionOf(
        info,
        [
          for (final (:required, :absent) in counts.cases)
            Variant(
              info.node,
              whole.copyWith(
                kinds: Kind.object,
                said: true,
                object: whole.object!.cased(required, absent),
                refs: const [],
                doc: Doc.none,
              ),
            ),
        ],
        exactlyOne: false,
        discriminator: null,
        view: view,
        hint: hint,
        slot: slot,
      );
    }
    final (:required, :absent) = counts.cases.single;
    keys = [
      for (final k in keys)
        if (!absent.contains(k)) k,
    ];
    // An open object its counts fill with the keys it requires has no
    // other.
    if (counts.closes) {
      info = info.copyWith(
        object: object.closedTo(keys.toSet().difference(conditional)),
      );
      return _object(info, view, hint, slot);
    }
    // An open object with keys it lacks: a class of no field, which says
    // them, with its other keys.
    final lacking =
        !object.closed &&
        (_keys.forbiddenOf(info).isNotEmpty || absent.isNotEmpty);
    if (keys.isEmpty && !lacking) {
      slot
        ?..list = (() => _map(info, view, hint))
        ..isMap = true;
      return _map(info, view, hint);
    }
    final decl = ClassDecl(_declName(slot, hint), info.noted, info.node.at);
    if (slot != null && slot.decl == null) slot.decl = decl;
    _declare(decl);
    if (_withoutFields) return RefType(decl);
    // Fields are lowered with the class between them and any typedef.
    _classes.add(false);
    decl.open = true;
    try {
      _fields(
        decl,
        info,
        view,
        keys,
        required: required,
        absent: absent,
        others: keys.isEmpty,
      );
    } finally {
      decl.open = false;
      _classes.removeLast();
    }
    return RefType(decl);
  }

  /// The fields of [decl], the class of [info]'s objects with [keys]: those
  /// in [required] are required too (by its counts), and no object has those
  /// in [absent]. With [others], the values of its other keys are kept,
  /// any value where it says nothing of them.
  void _fields(
    ClassDecl decl,
    Info info,
    View view,
    List<String> keys, {
    bool bytes = false,
    Set<String> required = const {},
    Set<String> absent = const {},
    bool others = false,
  }) {
    final object = info.object!;
    final members = NameAllocator();
    final always = <String>{};
    final fixed = <String, Object?>{};
    final read = <({String key, Info p, bool isRequired, Object? constant})>[];
    for (final key in keys) {
      final p = _valueAt(info, key);
      final isRequired =
          object.required.contains(key) || required.contains(key);
      final literals = p.literals;
      final constant =
          isRequired &&
          literals != null &&
          literals.length == 1 &&
          literals.single != null &&
          p.union == null;
      if (isRequired) always.add(key);
      if (constant) fixed[key] = literals.single;
      read.add((
        key: key,
        p: p,
        isRequired: isRequired,
        constant: constant ? literals.single : null,
      ));
    }
    // What its decoder checks is known before the types of its fields are, but
    // for the keys these make absent: a union among them that it is a variant
    // of reads it.
    final allowed = object.allowed;
    final lacking = {..._keys.forbiddenOf(info), ...absent};
    decl.shape = DecodeShape(
      kinds: Kind.object,
      required: always,
      // A closed object is not closed to the keys it lacks.
      allowed: object.closed ? allowed!.difference(lacking) : null,
      fixed: fixed,
      // Its own keys first, in their order, then those others say: a
      // closed object rejects them as an open one does.
      forbidden: {
        for (final k in object.properties.keys)
          if (lacking.contains(k)) k,
        ...lacking,
      },
    );
    final typed =
        <
          ({
            String key,
            Info p,
            Presence presence,
            Object? constant,
            DartType type,
          })
        >[];
    for (final (:key, :p, :isRequired, :constant) in read) {
      final propertyHint = decl.inside(_keyWords[key] ??= pascalCase(key));
      final type = constant != null
          ? constantType(constant)
          : bytes
          ? _lowerPart(p, view, propertyHint)
          : _inline(p, view, propertyHint);
      // Only the types of a union's members may tell that it admits no value.
      if (!isRequired && unaliased(type) == const NeverType()) {
        decl.shape = decl.shape.without(key);
        decl.unions.forEach(_reshape);
        continue;
      }
      final nullable = type.nullable;
      final Presence presence;
      if (isRequired) {
        presence = nullable ? Presence.requiredNullable : Presence.required;
      } else if (nullable) {
        presence = Presence.omittable;
      } else {
        presence = Presence.optional;
      }
      typed.add((
        key: key,
        p: p,
        presence: presence,
        constant: constant,
        type: type,
      ));
    }
    decl.additional =
        _otherValues(
          object,
          view,
          decl.inside('Value'),
          info.node.at,
          parts: bytes,
        ) ??
        (others || typed.isEmpty && !object.closed ? const AnyType() : null);
    // The field of the other keys keeps its name.
    if (decl.additional != null) members.allocate('additionalProperties');
    for (final (:key, :p, :presence, :constant, :type) in typed) {
      decl.fields.add(
        Field(
          json: key,
          name: memberName(key, members, reserved: reservedFields),
          type: type,
          presence: presence,
          constant: constant,
          hasConstant: constant != null,
          doc: p.noted,
        ),
      );
    }
  }

  /// The value [info]'s objects have at [key]: that of its property, also one
  /// a view leaves out, else the one additional properties or patterns give
  /// it, or any (also where a pattern Dart cannot read may match it),
  /// documented by the schemas not read that declare it.
  Info _valueAt(Info info, String key) {
    final object = info.object ?? ObjectFacet();
    if (object.properties.containsKey(key)) {
      return analyzer.valueAt(object, key);
    }
    var value = analyzer.meetNodes(
      info.node,
      othersAt(object, key) ?? const [],
    );
    if (object.conditionalKeys.contains(key)) {
      value = value.copyWith(
        doc: value.doc.orElse(analyzer.conditionalDoc(object, key)),
      );
    }
    return analyzer.declaringInside(value, saidOfKey(object.conditional, key));
  }

  /// An object without properties: a map of the values its other keys have.
  /// The map [info] admits (its values parts of a multipart body where
  /// [parts] is set).
  DartType _map(Info info, View view, TypeName hint, {bool parts = false}) {
    final object = info.object;
    if (object == null) return const MapType(AnyType());
    if (object.closed) return const MapType(NeverType());
    return MapType(
      _otherValues(object, view, hint + 'Value', info.node.at, parts: parts) ??
          const AnyType(),
    );
  }

  /// The type of the values of [object]'s keys that no property names, or
  /// `null` where it says nothing of them. Each set of keys
  /// [ObjectKeys.kinds] tells apart that its `propertyNames` admit has the
  /// values of the patterns its keys match, met, and the keys no pattern
  /// matches those of `additionalProperties` (any value without it, none
  /// where it is closed to them); a key whose value no value is is not there. Where Dart does
  /// not read which keys the patterns match, each pattern and
  /// `additionalProperties` gives values. The type every other is part of
  /// is the type; else any value, with a note at [at] where none is any
  /// value.
  DartType? _otherValues(
    ObjectFacet object,
    View view,
    TypeName hint,
    String at, {
    bool parts = false,
  }) {
    final additional = object.additional;
    if (object.closed || (additional == null && object.patterns.isEmpty)) {
      return null;
    }
    DartType value(List<Node> schemas) {
      if (schemas.isEmpty) return const AnyType();
      final info = analyzer.declaringInside(
        analyzer.meetNodes(schemas.first, schemas),
        saidOfOthers(object.conditional, object),
      );
      return parts ? _lowerPart(info, view, hint) : _inline(info, view, hint);
    }

    final some = [
      for (final schemas in _otherSchemas(object))
        if (value(schemas) case final t when t != const NeverType()) t,
    ];
    if (some.isEmpty) return const NeverType();
    final listed = some.length == 1 ? some : [...some.map(_onceListed)];
    for (final (i, t) in listed.indexed) {
      if (listed.every((u) => admitsAll(t, u))) return some[i];
    }
    // Where some keys have any value, the map is of any value anyway.
    if (!some.contains(const AnyType())) {
      _diagnostics.info(
        at,
        'a map whose values differ by key is Map<String, Object?>',
      );
    }
    return const AnyType();
  }

  /// The schemas of the values of [object]'s keys that no property names,
  /// for each set of keys ([_otherValues]).
  List<List<Node>> _otherSchemas(ObjectFacet object) {
    final others = object.closedBeyondPatterns
        ? null
        : object.additional ?? const <Node>[];
    final kinds = _keys.kinds(object);
    if (kinds != null) {
      return [
        for (final (:schemas, :rejecting) in kinds)
          if (rejecting.isEmpty)
            if (schemas.isNotEmpty) schemas else ?others,
      ];
    }
    final byPattern = <String, List<Node>>{};
    for (final (pattern, s) in object.patterns) {
      (byPattern[pattern] ??= []).add(s);
    }
    return [?others, ...byPattern.values];
  }

  /// Settles the warnings of the nots and `if`s in the values of [info]'s
  /// properties, items and other keys (`Analyzer.settleIgnored`), in each of
  /// its variants: also where its type is that of a schema it refers to. A
  /// variant is [of] the schema that has the union, where they may be.
  void _settleIgnored(Info info, View view, [Node? of]) {
    final node = of ?? info.node;
    for (final v in info.union?.variants ?? const <Variant>[]) {
      _settleIgnored(v.info, view, node);
    }
    final object = info.object;
    final array = info.array;
    for (final schemas in [
      for (final facet in object?.properties.values ?? const <PropertyFacet>[])
        for (final part in facet.parts ?? [facet]) part.schemas,
      if (object != null && !object.closed) ..._otherSchemas(object),
      ...?array?.prefix,
      ?array?.items,
      for (final any in array?.anyOf ?? const <ItemsAnyOf>[])
        ...any.alternatives,
    ]) {
      analyzer.settleIgnored(node, schemas);
    }
    // Of listed values, each is decided by its keys.
    if (object != null &&
        object.names.isNotEmpty &&
        info.literals == null &&
        info.effectiveKinds & Kind.object != 0 &&
        !_isAny(info, view)) {
      _keys.settleNames(object);
    }
  }

  DartType _literals(
    Info info,
    List<Object?> literals,
    TypeName hint,
    _Slot? slot,
  ) {
    final nullable = literals.contains(null);
    final values = [for (final v in literals) ?v];
    final DartType type;
    if (values.isEmpty) {
      return const NeverType(nullable: true);
    } else if (values.every((v) => v is bool) &&
        values.contains(true) &&
        values.contains(false)) {
      type = const PrimType(Prim.boolean);
    } else {
      type = RefType(_enum(info.noted, info.node.at, values, hint, slot, null));
    }
    return nullable ? type.asNullable : type;
  }

  EnumDecl _enum(
    Doc doc,
    String at,
    List<Object?> values,
    TypeName hint,
    _Slot? slot,
    List<String?>? titles,
  ) {
    final (members, valueType) = enumValues(values, titles);
    final decl = EnumDecl(_declName(slot, hint), doc, at, members, valueType);
    if (slot != null && slot.decl == null) slot.decl = decl;
    _declare(decl);
    return decl;
  }

  /// A union of the kinds a schema admits (`type: [string, integer]`).
  DartType _kindUnion(
    Info info,
    int kinds,
    View view,
    TypeName hint,
    _Slot? slot,
  ) {
    final variants = <(Info, Node)>[];
    for (final k in const [
      Kind.object,
      Kind.array,
      Kind.string,
      Kind.number,
      Kind.boolean,
    ]) {
      final part = k == Kind.number ? kinds & Kind.number : kinds & k;
      if (part == 0) continue;
      // The union says what the schema says of itself.
      variants.add((
        info.copyWith(
          kinds: part,
          said: true,
          doc: k == Kind.object ? info.objectsDoc : Doc.none,
        ),
        info.node,
      ));
    }
    return _unionOf(
      info,
      [for (final (i, n) in variants) Variant(n, i)],
      exactlyOne: true,
      discriminator: null,
      view: view,
      hint: hint,
      slot: slot,
    );
  }

  DartType _union(Info info, View view, TypeName hint, _Slot? slot) {
    final union = info.union!;
    return _unionOf(
      info,
      union.variants,
      exactlyOne: union.exactlyOne,
      discriminator: union.discriminator,
      view: view,
      hint: hint,
      slot: slot,
    );
  }

  DartType _unionOf(
    Info info,
    List<Variant> all, {
    required bool exactlyOne,
    required Discriminator? discriminator,
    required View view,
    required TypeName hint,
    required _Slot? slot,
    // How a member is lowered where not as elsewhere: as a part of a
    // multipart body, or as such a body.
    DartType Function(Info info, View view, TypeName hint)? lowerMember,
  }) {
    // A member that admits no value here, where a key it requires may be left
    // out, is none. What that reads is said where the members are lowered.
    bool admitsNone(Variant v) => analyzer.speculate(
      () => analyzer.admitsNone(
        v.info,
        omits: (object, key, value) => _keys.omits(object, key, value, view),
      ),
    );
    var variants = [
      for (final v in all)
        for (final part in ofEachKind(v))
          if (!admitsNone(part)) part,
    ];
    // Of a union one list type is left of, the notes its members' lists
    // have are one, of the union's schema.
    final notesFrom = _diagnostics.infos.length;
    DartType oneType(DartType type) {
      if (type is ListType) {
        _diagnostics.gather(notesFrom, _differByPosition, {
          for (final v in variants) v.info.node.at,
        }, info.node.at);
      }
      return type;
    }

    variants = _variants.wholeKindsOut(variants);
    variants = _variants.exclusive(variants, view);
    final nullable = variants.any((v) => v.info.admitsNull);
    final rest = [
      for (final v in variants)
        if (v.info.effectiveKinds & ~Kind.nul != 0) v,
    ];
    if (rest.isEmpty) {
      return nullable ? const NeverType(nullable: true) : const NeverType();
    }
    // Members that only list values are one enum.
    if (rest.every((v) => v.info.literals != null && v.info.alias == null)) {
      final values = <Object?>[];
      final titles = <String?>[];
      for (final v in rest) {
        for (final value in v.info.literals!) {
          if (value == null) continue;
          values.add(value);
          titles.add(
            v.info.literals!.where((x) => x != null).length == 1
                ? v.info.doc.title
                : null,
          );
        }
      }
      if (values.every((v) => v is bool) &&
          values.contains(true) &&
          values.contains(false)) {
        return nullable
            ? const PrimType(Prim.boolean, nullable: true)
            : const PrimType(Prim.boolean);
      }
      final type = RefType(
        _enum(info.noted, info.node.at, values, hint, slot, titles),
      );
      return nullable ? type.asNullable : type;
    }
    // One member left is the union: the schema is that member (with the
    // null it admits, where the union does).
    if (rest.length == 1) {
      final member = rest.single.info;
      final vInfo = member.copyWith(doc: info.doc.orElse(member.doc));
      _memberOf[vInfo] = (info, 0);
      final type = lowerMember != null
          ? lowerMember(vInfo, view, hint)
          : _lower(vInfo, view, hint, slot);
      return oneType(nullable ? type.asNullable : type.nonNull);
    }
    // The union is declared before the types of its variants.
    final position = decls.length;
    // A variant that refers to the union refers to a typedef that names
    // what the union is, which admits what the members lowered so far do.
    final lowered = <(Variant, DartType)>[];
    // The member the union is left with, if it is: the types made for it are
    // named as the schema's.
    Variant? alone;
    // The union, where it is declared under a name of its own: the types made
    // for its members are named after it.
    UnionDecl? declared;
    final outer = _hinted;
    final made = _hinted = Set.identity();
    AliasDecl? early;
    if (slot != null && slot.decl == null) {
      final s = slot;
      s.union = () {
        final alias = early = AliasDecl(s.name, info.noted, info.node.at);
        loweredSoFar[alias] = lowered;
        return alias;
      };
    }
    _classes.add(true);
    // A variant of a oneOf or anyOf member is numbered by that member's
    // position; one of several of a kind made of one schema (by counts, by
    // the keys others depend on, a side of if) by its own. So are all those of
    // unions met, where one member is met with several.
    String kindOf(Variant v) =>
        '${v.member.key} ${v.info.effectiveKinds & ~Kind.nul}';
    final ofKind = <String, int>{};
    for (final v in rest) {
      ofKind.update(kindOf(v), (n) => n + 1, ifAbsent: () => 1);
    }
    final met = rest.any((v) => v.metWith.isNotEmpty && ofKind[kindOf(v)]! > 1);
    try {
      for (var i = 0; i < rest.length; i++) {
        final v = rest[i];
        final vInfo = v.info.admitsNull ? _withoutNullInfo(v.info) : v.info;
        _memberOf[vInfo] = (info, i);
        final position = switch (memberPlace(v.member)) {
          final place? when !met && ofKind[kindOf(v)] == 1 => place.position,
          _ => i,
        };
        final memberHint = TypeName(
          () => identical(v, alone)
              ? hint.text
              : '${declared?.name ?? hint.text}${variantHint(v, position)}',
          ofOperation: () => hint.ofOperation,
        );
        final type = lowerMember != null
            ? lowerMember(vInfo, view, memberHint)
            : _inline(vInfo, view, memberHint);
        lowered.add((v, type.nonNull));
      }
    } finally {
      _hinted = outer..addAll(made);
      _classes.removeLast();
      slot?.union = null;
    }
    final referred = early;
    final madeIn = _madeIn.putIfAbsent(info.node.key, Set.identity)
      ..addAll(made);
    // Whether [decl] is a member's own: made for one written in the union,
    // also where a `$ref` reached it first or it was lowered with the union
    // in the other view, not for a schema a member refers to.
    bool own(Decl decl) =>
        madeIn.contains(decl) ||
        (_madeFor[decl]?.$1.startsWith('${info.node.key}/') ?? false);
    // Each member with its type, typedefs as the types they name, but those
    // of the schemas the union is inside: what they name is known or not by
    // which of the two is lowered first, so that their schemas tell which
    // those are.
    final apart = aliasesAround(
      [for (final (_, t) in lowered) t],
      _unnamedList,
      (alias) => analyzer.reaches(_typedefOf[alias]!, info.node),
    );
    final plain = [
      for (final (v, t) in lowered)
        (
          v,
          unaliased(t) is NeverType
              ? const NeverType()
              : _listed(t, info.node, apart),
        ),
    ];
    final referredTo = [
      for (final (_, t) in plain)
        if (t case RefType(:final decl) when !own(decl)) decl,
    ];
    // Whether the class or tuple [decl] is half made: the schema a member refers
    // to, or one an item of the tuple does, holds the union, or a JSON Pointer
    // in it led here.
    final halfMade = <Decl, bool>{};
    // Whether [type] is that of a list or map whose type is not known yet, though
    // it does not hold the union: a JSON Pointer in it led here.
    bool unknown(DartType type) => switch (type) {
      ListType(item: final inner) ||
      MapType(value: final inner) => unknown(inner),
      RefType(decl: final AliasDecl alias) =>
        !alias.settled && !_holds(alias, info.node),
      _ => false,
    };
    bool half(Decl decl) => halfMade[decl] ??=
        decl.open ||
        (decl is TupleDecl || !own(decl)) && holdsOpen(decl) ||
        decl is ClassDecl && decl.fields.any((f) => unknown(f.type));
    // The class or tuple [decl], a member's, lowered apart ([_whole]): that
    // member's type or, where a union the member refers to is not that class
    // there, as it was reached inside the class, the class made there for its
    // schema. With it, the typedefs [apart] in it.
    final wholes = <Decl, (Decl, Set<AliasDecl>)?>{};
    // The type of the member [v], lowered apart.
    DartType wholeType(Variant v) {
      // The union first: reached from inside the member's class, it would
      // be typed while that is half made there.
      _whole._inline(info, view, hint);
      return unaliased(_whole._inline(v.info, view, hint));
    }

    (Decl, Set<AliasDecl>)? whole(Decl decl) => wholes.putIfAbsent(
      decl,
      () => analyzer.speculate(() {
        final (v, _) = plain.firstWhere((p) => p.$2 == RefType(decl));
        final type = wholeType(v);
        final made = [
          if (type case RefType(:final decl)) decl,
          for (final MapEntry(:key, value: slot) in _slots.entries)
            if (slot.decl == decl) ?_whole._slots[key]?.decl,
        ].where((d) => d is ClassDecl || d is TupleDecl);
        bool around(AliasDecl alias) =>
            analyzer.reaches(_whole._typedefOf[alias]!, info.node);
        return made
            .map(
              (d) =>
                  (d, aliasesAround([RefType(d)], _whole._unnamedList, around)),
            )
            .firstOrNull;
      }),
    );
    // The classes or tuples [a] and [b] of two members as they are compared,
    // with the typedefs [apart] in them: where one is half made, both as they
    // are once whole. `null` where they are not.
    (D, D, Set<AliasDecl>)? comparable<D extends Decl>(D a, D b) {
      if (_comparing || !half(a) && !half(b)) {
        return a.open || b.open ? null : (a, b, apart);
      }
      return [
        if ((whole(a), whole(b)) case (
          (final D x, final inX),
          (final D y, final inY),
        ))
          (x, y, {...inX, ...inY}),
      ].firstOrNull;
    }

    bool admits(ClassDecl a, ClassDecl b) =>
        [?comparable(a, b)].any((p) => classAdmitsAll(p.$1, p.$2));
    bool sameClasses(ClassDecl a, ClassDecl b) => [?comparable(a, b)]
        .any((p) => sameClass(p.$1, p.$2, (t) => _listed(t, null, const {})));
    // The tuple [b] as it is compared, where it is [a], item for item.
    TupleDecl? alike(TupleDecl a, TupleDecl b) => switch (comparable(a, b)) {
      (final x, final y, final apart) when sameDecl(x, y, {}, apart) => y,
      _ => null,
    };
    // Whether the list [type], that of the member [v], holds every item of the
    // tuple [c], compared as [comparable] says.
    bool listHolds(Variant v, DartType type, TupleDecl c) {
      final (list, tuple, inIt) = _comparing || !half(c)
          ? (type, c, apart)
          : (
              analyzer.speculate(() => wholeType(v)),
              whole(c)?.$1,
              whole(c)?.$2 ?? apart,
            );
      return list is ListType &&
          tuple is TupleDecl &&
          !tuple.open &&
          tuple.items.every((i) => admitsAll(list.item, i, inIt));
    }

    // Where the first member of each class is.
    final positions = Map<Decl, int>.identity();
    for (final (i, (_, t)) in plain.indexed) {
      if (t case RefType(:final decl)) positions.putIfAbsent(decl, () => i);
    }
    // Whether decoding tries the class [a] before [b], as [bySpecificity]
    // orders them.
    bool triedBefore(ClassDecl a, ClassDecl b) {
      bool narrower(ClassDecl a, ClassDecl b) => [?comparable(a, b)].any(
        (p) => p.$1.shape.within(p.$2.shape) && !p.$2.shape.within(p.$1.shape),
      );
      return narrower(a, b) || positions[a]! < positions[b]! && !narrower(b, a);
    }

    // Whether the objects of [b], left out for [a], which holds them, are
    // decoded as [a]: no other member's class that drops a key of theirs is
    // tried between the two. A discriminator selects [a] for them.
    bool reached(ClassDecl a, ClassDecl b) => !plain.any(
      (o) => switch (o.$2) {
        RefType(decl: final ClassDecl c) =>
          discriminator == null &&
              c != a &&
              c != b &&
              [?comparable(c, b)].any(
                // One with additionalProperties keeps every key.
                (p) =>
                    p.$1.additional == null &&
                    !keepsKeys(p.$1, p.$2) &&
                    !p.$1.shape.apart(p.$2.shape),
              ) &&
              triedBefore(b, c) &&
              triedBefore(c, a),
        _ => false,
      },
    );
    // Values of a kind another member admits whole are that member's.
    final kept = <(Variant, DartType)>[];
    // The members left out as another's class holds their values, each with
    // its class.
    final left = <(Variant, Decl)>[];
    // Whether the class [decl] is a member's own and another member's is
    // alike: one kept before it, or that of a schema one refers to.
    bool repeats(Decl decl, bool Function(Decl other) alike) =>
        own(decl) &&
        (referredTo.any(alike) ||
            kept.any(
              (k) => switch (k.$2) {
                RefType(decl: final other) => alike(other),
                _ => false,
              },
            ));
    for (final (i, (v, t)) in plain.indexed) {
      // A member admitting no value adds none.
      if (t is NeverType) continue;
      final written = lowered[i].$2;
      // Typedefs of one type are that type.
      final same = kept.indexWhere((k) => _listed(k.$2, info.node, apart) == t);
      if (same >= 0) {
        if (kept[same].$2 != written) {
          kept[same] = (kept[same].$1, t);
        }
        continue;
      }
      // A tuple's class made for a member that another member's is, item for
      // item, is that class, as the record of their items would be one type.
      if (t case RefType(decl: final TupleDecl c)
          when repeats(c, (o) => o is TupleDecl && alike(c, o) != null)) {
        left.add((v, c));
        continue;
      }
      // In anyOf, a class made for a member that another member's class is,
      // field for field, is that class. (In oneOf, a value both admit is in
      // neither, but the same class does not say the members admit the same
      // values.)
      if (t case RefType(decl: final ClassDecl c)
          when !exactlyOne &&
              repeats(
                c,
                (o) => o is ClassDecl && sameClasses(c, o) && reached(o, c),
              )) {
        left.add((v, c));
        continue;
      }
      final listed = _unnamedList(t);
      if (plain.any((o) => o.$2 != t && subsumes(o.$2, listed))) continue;
      // In anyOf, a list of items another list's items are a part of adds
      // none.
      if (!exactlyOne &&
          t is ListType &&
          plain.any(
            (o) =>
                o.$2 is ListType &&
                o.$2 != t &&
                !admitsAll(t, o.$2, apart) &&
                admitsAll(o.$2, t, apart),
          )) {
        continue;
      }
      // So does a tuple whose items those of another tuple or of a list hold.
      if (t case RefType(decl: final TupleDecl c)
          when !exactlyOne &&
              plain.any(
                (o) => switch (o.$2) {
                  RefType(decl: final TupleDecl d) =>
                    d != c &&
                        [?comparable(d, c)].any(
                          (p) =>
                              tupleAdmitsAll(p.$1, p.$2) &&
                              !tupleAdmitsAll(p.$2, p.$1),
                        ),
                  ListType() => listHolds(o.$1, o.$2, c),
                  _ => false,
                },
              )) {
        left.add((v, c));
        continue;
      }
      // So does a class of objects another member's class admits every one
      // of.
      if (t case RefType(decl: final ClassDecl c)
          when !exactlyOne &&
              plain.any(
                (o) => switch (o.$2) {
                  RefType(decl: final ClassDecl d) =>
                    d != c && admits(d, c) && !admits(c, d) && reached(d, c),
                  _ => false,
                },
              )) {
        left.add((v, c));
        continue;
      }
      if (v.info.literals != null &&
          plain.any(
            (o) =>
                o.$2 is PrimType &&
                o.$1.info.literals == null &&
                primAdmitsAll(o.$2 as PrimType, v.info),
          )) {
        continue;
      }
      if (t is AnyType) {
        // A member admitting anything makes the union any value.
        return nullable ? const AnyType() : const AnyType(nullable: false);
      }
      kept.add((v, written));
    }
    if (kept.isEmpty) {
      return nullable ? const NeverType(nullable: true) : const NeverType();
    }
    // A member's own class holds the values of those left out for it, which
    // need not meet its constraints. Lowered again, in the other view or as a
    // body, the union may have the class it had, which may be documented as
    // the schema by then: only those not left out before are read.
    if (left.isNotEmpty) {
      void note(Decl decl) {
        final before = _notedWith[decl] ?? const {};
        for (final (v, other) in left) {
          if (before.contains(v.member.key)) continue;
          noteBoth(
            decl,
            other,
            own,
            (key) => _valueAt(v.info, key).noted,
            (a, b) => half(b) ? admits(a, b) : classAdmitsAll(a, b),
            alike,
          );
        }
        _notedWith[decl] = {...before, for (final (v, _) in left) v.member.key};
      }

      for (final (v, t) in kept) {
        if (t case RefType(:final decl)) {
          if (own(decl)) {
            note(decl);
          } else if (decl.open && v.info.alias == null) {
            // A JSON Pointer to the member led here: its class has no fields
            // yet.
            _toNote.add(() => note(decl));
          }
        }
      }
    }
    // The one type left is the union's, but one that would make a typedef
    // refer to itself.
    // A typedef reached through a class or union refers to itself through it.
    // So does one that holds the union, not one that a JSON Pointer in it led
    // here from.
    bool direct(AliasDecl alias) =>
        _making[alias]!.$1.depth >= _classes.length && _holds(alias, info.node);
    if (kept.length == 1 && !cyclic(kept.single.$2, referred, direct)) {
      final type = kept.single.$2;
      alone = kept.single.$1;
      // What is declared for the one member left (no typedef) is the
      // schema's, by its name, but one that has a name: made before the union
      // was lowered, for what refers to the member by its anchor, or for the
      // union's read view, which its write view may reach first. The member's
      // constraints are not those of the values of the others, which it
      // holds, where they admit any.
      final holdsOthers = plain.any(
        (p) => !identical(p.$1, alone) && p.$2 is! NeverType,
      );
      if (type case RefType(:final decl)
          when decl is! AliasDecl &&
              slot != null &&
              (slot.decl == null || slot.decl == referred) &&
              own(decl) &&
              (made.contains(decl) ||
                  _madeFor[decl]?.$2 == view &&
                      decls.indexOf(decl, position) >= 0)) {
        decl
          ..typeName = slot.name
          ..doc = info.noted.orElse(
            holdsOthers ? decl.doc.withConstraints(const {}) : decl.doc,
          );
        slot.decl = decl;
        if (referred != null) {
          referred.giveWayTo(decl);
          _reshare(referred, type);
        }
        _hinted.add(decl);
      } else if (type case RefType(:final decl)
          when lowerMember != null &&
              decl is! AliasDecl &&
              made.contains(decl)) {
        // Written out with bytes, it has no slot.
        decl.doc = info.noted.orElse(
          holdsOthers ? decl.doc.withConstraints(const {}) : decl.doc,
        );
      }
      return oneType(nullable ? type.asNullable : type);
    }
    final shapes = [for (final (v, _) in kept) _variants.shape(v.info, view)];
    // Written out with bytes, a union is not that of its members elsewhere.
    final structural =
        lowerMember == null &&
        referred == null &&
        (slot == null || slot.guard) &&
        discriminator == null &&
        kept.every(
          (k) => hasWord(k.$2) && (k.$1.info.alias != null || k.$2 is PrimType),
        ) &&
        !_listsItself(info.node, [for (final (v, _) in kept) v.info], view);
    // Of members of kinds apart, one admits a value at most: oneOf and
    // anyOf are the same union then, in any order.
    // Numbers are of one kind: `1` is an int and a double.
    final byKinds = [
      for (final (i, (_, t)) in kept.indexed)
        (
          switch (shapes[i].kinds) {
            final k when k & Kind.number != 0 => k | Kind.number,
            final k => k,
          },
          t,
        ),
    ]..sort((a, b) => a.$1 - b.$1);
    var before = 0;
    final kindsApart = byKinds.every((m) {
      final apart = before & m.$1 == 0;
      before |= m.$1;
      return apart;
    });
    // Shared, such a union is one of them.
    if (structural && kindsApart) exactlyOne = true;
    final members = [for (final (_, t) in kept) t];
    final key = !structural
        ? null
        : _Shared(
            [
              for (final t in kindsApart ? byKinds.map((m) => m.$2) : members)
                _sharedAs(t),
            ],
            view,
            exactlyOne: exactlyOne,
          );
    if (key != null) {
      final known = _shared[key];
      if (known != null) {
        final type = RefType(known);
        return nullable ? type.asNullable : type;
      }
    }
    final decl = UnionDecl(
      referred?.typeName ??
          (structural
              ? ask(TypeName(() => sharedName(members)))
              : _declName(slot, hint)),
      // What a schema says of its values is not so of those of the others
      // that share the union.
      structural ? Doc.none : info.noted,
      info.node.at,
      exactlyOne: exactlyOne,
    );
    if (referred != null) {
      referred.giveWayTo(decl);
      _reshare(referred, RefType(decl));
    }
    if (key != null) {
      _shared[key] = decl;
      decls.insert(position, decl);
    } else {
      if (slot != null && (slot.decl == null || slot.decl == referred)) {
        slot.decl = decl;
      }
      _declare(declared = decl, position);
    }
    decl.discriminator = discriminator?.propertyName;
    // The members of each type left: its own, and those left out whose
    // objects it holds, for which the discriminator selects it.
    final membersOf = [
      for (final (v, _) in kept) [v],
    ];
    if (discriminator != null) {
      for (final (v, t) in plain) {
        if (kept.any((k) => identical(k.$1, v))) continue;
        final holder = kept.indexWhere(
          (k) => holdsObjects(spelledOut(k.$2, apart), t, admits),
        );
        if (holder >= 0) membersOf[holder].add(v);
      }
    }
    for (var i = 0; i < kept.length; i++) {
      final (v, type) = kept[i];
      // A class, tuple's class, enum or union implements the union itself,
      // once.
      final implementing = switch (type) {
        RefType(nullable: false, decl: final d) when d != decl =>
          switch (unionsOf(d)) {
            final unions? when !unions.contains(decl) => unions,
            _ => null,
          },
        _ => null,
      };
      final direct = implementing != null;
      implementing?.add(decl);
      decl.variants.add(
        VariantDecl(
          wrapper: direct
              ? null
              : ask(TypeName(() => wrapperName(decl.name, type, i))),
          type: type,
          shape: switch (type) {
            RefType(decl: ClassDecl(:final shape)) when direct => shape,
            RefType(decl: UnionDecl(:final variants)) when direct =>
              commonShape([for (final w in variants) w.shape]),
            _ => shapes[i],
          },
          at: v.member.at,
          discriminatorValues: {
            for (final m in membersOf[i])
              ..._variants.discriminatorValues(discriminator, m),
          }.toList(),
          discriminatorDefault: membersOf[i].any(
            (m) => _variants.isDefault(discriminator, m),
          ),
        ),
      );
    }
    decl.decodeOrder = bySpecificity(decl.variants);
    if (exactlyOne) _oneOfs.add(decl);
    final type = RefType(decl);
    return nullable ? type.asNullable : type;
  }

  /// Whether a value of one of [members], those of the union at [union], holds
  /// one of the union in [view] through lists, maps and unions with no name
  /// alone, with no class or named union between: it is then declared where it
  /// is, not shared by its members' types.
  bool _listsItself(Node union, Iterable<Info> members, View view) {
    final seen = <String>{};
    late final bool Function(Info info) inside;
    bool holds(Node node) {
      var info = analyzer.analyze(node);
      while (info.alias != null && info.alias!.key != info.node.key) {
        info = analyzer.analyze(info.alias!);
      }
      final key = info.node.key;
      if (key == union.key) return true;
      return seen.add(key) &&
          !(_names.containsKey(key) && _isUnion(info)) &&
          inside(info.copyWith(clearAlias: true));
    }

    inside = (info) {
      if (info.alias case final alias?) return holds(alias);
      if (info.literals != null) return false;
      if (info.union case final union?) {
        return union.variants.any((v) => inside(v.info));
      }
      final object = info.effectiveKinds & Kind.object == 0
          ? null
          : info.object;
      final array = info.effectiveKinds & Kind.array == 0 ? null : info.array;
      return [
        if (object != null &&
            !object.closed &&
            _keys.inView(info, view).isEmpty)
          for (final schemas in _otherSchemas(object)) ...schemas,
        if (array != null && !_isTuple(array)) ...[
          for (final schemas in array.prefix) ...schemas,
          if (!array.closed) ...array.items,
        ],
      ].any(holds);
    };
    return members.any(inside);
  }

  /// Whether [array] has one length, that of its first items: a class of them.
  static bool _isTuple(ArrayFacet array) {
    final count = array.prefix.length;
    return count > 0 &&
        (array.minItems ?? 0) >= count &&
        (array.closed || array.maxItems == count);
  }

  /// Whether the type of [info] is a union: of two members or more, or kinds.
  static bool _isUnion(Info info) {
    final kinds = info.effectiveKinds & ~Kind.nul;
    if (info.union case final union?) {
      return union.variants
              .where((v) => v.info.effectiveKinds & ~Kind.nul != 0)
              .length >
          1;
    }
    return info.literals == null &&
        ![Kind.object, Kind.array].any((k) => kinds == k);
  }

  /// Whether the schema of [alias], a typedef whose type is not known yet, holds
  /// the one at [union]; the typedef a union is given holds it.
  bool _holds(AliasDecl alias, Node union) => switch (_making[alias]) {
    (_, final node) => analyzer.reaches(node, union),
    null => true,
  };

  Info _withoutNullInfo(Info info) {
    final literals = info.literals;
    final out = info.copyWith(
      kinds: info.effectiveKinds & ~Kind.nul,
      said: true,
      literals: literals == null ? null : [for (final v in literals) ?v],
    );
    // The same schema, but for null: guarded as the schema it is of.
    _origin[out] = _origin[info] ?? info;
    return out;
  }

  /// The schema an [Info] made without `null` is of.
  final Expando<Info> _origin = Expando();
}
