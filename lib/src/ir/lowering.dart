/// Stage 1 → Stage 2: Dart types and declarations for schemas.
library;

import '../diagnostics.dart';
import '../loader/document.dart';
import '../loader/pointer.dart';
import 'analyzer.dart';
import 'analyzer/facets.dart';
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
  final String Function() _name, {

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
  String? _allocated;

  /// The declaration's name.
  String get name => _allocated ??= _name();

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

  /// While a union is lowered for it: makes the typedef a variant that
  /// refers to it refers to, which names the union's declaration, or the
  /// one type the union is.
  AliasDecl Function()? union;
}

/// A class (or union) whose members are being lowered.
final class _Boundary {
  /// Whether a typedef made outside it is referred to inside it: a union
  /// is then declared where it is, not shared by its members' types.
  bool crossed = false;
}

/// Lowers schemas to Dart types, declaring classes, enums, unions and
/// typedefs.
final class Lowering {
  /// Creates a lowering, whose fields take no name of [reservedFields].
  new(this.analyzer, this.types, {this.reservedFields = reservedMembers})
    : _apart = false,
      _comparing = {} {
    final keys = ObjectKeys(analyzer);
    _keys = keys;
    _items = ArrayItems(analyzer);
    _multipart = Parts(analyzer, keys);
    _variants = Variants(analyzer, keys);
    _views = ViewDifferences(analyzer, keys);
  }

  /// A lowering of [real]'s schemas apart from it, for [_isTargetType]:
  /// with its names, and none of its declarations.
  new _apart(Lowering real)
    : analyzer = real.analyzer,
      types = NameAllocator(),
      reservedFields = real.reservedFields,
      _apart = true,
      _comparing = real._comparing,
      _keys = real._keys,
      _items = real._items,
      _multipart = real._multipart,
      _variants = real._variants,
      _views = real._views.copy() {
    _names.addAll(real._names);
    _namedNodes.addAll(real._namedNodes);
    _inputNames.addAll(real._inputNames);
    _docs.addAll(real._docs);
  }

  /// The keys of objects.
  late final ObjectKeys _keys;

  /// The items of arrays.
  late final ArrayItems _items;

  /// Which parts of a multipart body are bytes.
  late final Parts _multipart;

  /// The members of unions.
  late final Variants _variants;

  /// Which schemas differ by view.
  late final ViewDifferences _views;

  /// Whether it lowers apart ([Lowering._apart]): the schemas a schema is
  /// in are not lowered first, as no name it makes is kept.
  final bool _apart;

  /// The comparisons [_isTargetType] is making, as keys.
  final Set<String> _comparing;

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
  final Map<String, String> _names = {};

  /// Names of the write views of named schemas, by node key.
  final Map<String, String> _inputNames = {};

  /// Unions by their variants' types, shared where equal.
  final Map<String, UnionDecl> _structural = {};

  /// The classes and unions whose members are being lowered, innermost
  /// last.
  final List<_Boundary> _classes = [];

  /// Docs of named schemas, by node key, where what names them documents
  /// them: a component that is only a `$ref` to them.
  final Map<String, Doc> _docs = {};

  /// Names [node] [name]: it is declared under that name, documented by
  /// [doc] where it is given, and by its own annotations where that lacks
  /// them.
  void name(Node node, String name, {Doc? doc}) {
    _names[node.key] = name;
    _namedNodes[node.key] = node;
    if (doc != null) _docs[node.key] = doc;
  }

  /// The named schemas, by node key.
  final Map<String, Node> _namedNodes = {};

  /// Names the write view of [node].
  void nameInput(Node node, String name) => _inputNames[node.key] = name;

  /// Whether [node] is named.
  bool isNamed(Node node) => _names.containsKey(node.key);

  /// The [decls] that the named schemas' declarations and the types [used]
  /// reach, in order: one made for a schema whose type was then left out
  /// (a tuple's item, where the list is `List<Object?>`; a union's member
  /// another admits whole) is not declared.
  List<Decl> reached(Iterable<DartType> used) {
    final seen = Set<Decl>.identity();
    final queue = <Decl>[
      for (final slot in _slots.values)
        if (slot.named) ?slot.decl,
    ];
    void visit(DartType type) {
      switch (type) {
        case RefType(:final decl):
          queue.add(decl);
        case ListType(:final item):
          visit(item);
        case StreamType(item: final item?):
          visit(item);
        case MapType(:final value):
          visit(value);
        default:
          break;
      }
    }

    used.forEach(visit);
    while (queue.isNotEmpty) {
      final decl = queue.removeLast();
      if (!seen.add(decl)) continue;
      switch (decl) {
        case ClassDecl():
          for (final f in decl.fields) {
            visit(f.type);
          }
          if (decl.additional case final additional?) visit(additional);
          // The unions it is a variant of are what it implements.
          queue.addAll(decl.unions);
        case UnionDecl():
          for (final v in decl.variants) {
            visit(v.type);
          }
          queue.addAll(decl.unions);
        case AliasDecl():
          visit(decl.target);
        case HolderDecl():
          visit(decl.value);
        case TupleDecl():
          decl.items.forEach(visit);
        case EnumDecl():
          queue.addAll(decl.unions);
      }
    }
    return [
      for (final d in decls)
        if (seen.contains(d)) d,
    ];
  }

  /// The type of the named schema [node] in [view].
  DartType named(Node node, View view) =>
      _viaTarget(node, view, _names[node.key] ?? 'Schema');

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

  /// The type of [info] in [view]; a declaration it needs is named after
  /// [hint].
  DartType lower(Info info, View view, String hint) =>
      _lower(info, view, hint, null);

  /// The type of a multipart body's schema in [view]: an object whose
  /// binary parts are bytes ([_lowerPart]), written out where it has some
  /// (also where it is a `$ref`, whose type has strings there); a union
  /// with a member that has some is written out with its members so.
  DartType lowerMultipart(Info info, View view, String hint) {
    final target = info.alias == null
        ? info
        : analyzer.analyze(info.alias!).copyWith(clearAlias: true);
    final union = target.union;
    if (union != null &&
        union.variants.any((v) => _multipart.bodyHasBytes(v.info, view))) {
      return _nullability(
        _unionOf(
          target,
          union.variants,
          exactlyOne: union.exactlyOne,
          discriminator: union.discriminator,
          view: view,
          hint: hint,
          slot: null,
          lowerMember: _multipartObject,
        ),
        info.admitsNull,
      );
    }
    return _multipartObject(info, view, hint);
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
    return _nullability(_array(target, view, hint, null), info.admitsNull);
  }

  /// Whether the next [_array] lowers its items as parts ([_lowerPart]).
  bool _parts = false;

  /// The type of [info], a multipart body or a member of one, in [view], as
  /// [lowerMultipart] says of an object.
  DartType _multipartObject(Info info, View view, String hint) {
    final target = info.alias == null
        ? info
        : analyzer.analyze(info.alias!).copyWith(clearAlias: true);
    if (target.object == null ||
        target.effectiveKinds & ~Kind.nul != Kind.object) {
      return lower(info, view, hint);
    }
    final keys = _keys.inView(target, view);
    if (!_multipart.partsHaveBytes(target, keys)) {
      return lower(info, view, hint);
    }
    if (keys.isEmpty) {
      return _nullability(
        _map(target, view, hint, parts: true),
        info.admitsNull,
      );
    }
    final decl = ClassDecl(types.allocate(hint), target.noted, target.node.at);
    decls.add(decl);
    _fields(decl, target, view, keys, bytes: true);
    return RefType(decl);
  }

  /// Whether [info] is binary content (`format: binary` strings).
  bool isBinary(Info info) => _multipart.isBinary(info);

  /// The type of [p] as a part of a multipart body: bytes where it is binary
  /// content, a list of bytes for a list of it; a union with a member that
  /// has bytes is written out here with them. Any other part (an object
  /// part is JSON text) is as elsewhere.
  DartType _lowerPart(Info p, View view, String hint) {
    if (_multipart.isBinary(p)) {
      return p.admitsNull ? const BytesType(nullable: true) : const BytesType();
    }
    if (_multipart.isBinaryList(p)) {
      return ListType(const BytesType(), nullable: p.admitsNull);
    }
    final target = p.alias == null
        ? p
        : analyzer.analyze(p.alias!).copyWith(clearAlias: true);
    final union = target.union;
    if (union != null && _multipart.hasBytes(p)) {
      return _nullability(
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
    return lower(p, view, hint);
  }

  /// The type of [target].
  DartType _viaTarget(Node target, View view, String hint) {
    _views.see(target);
    final v = view == View.write && differs(target) ? View.write : View.read;
    final key = '${target.key}|${v.name}';
    final namedName = _names[target.key];
    if (namedName == null && !_apart && !_slots.containsKey(key)) {
      _lowerOwner(target, v);
    }
    final known = _slots[key];
    final analyzed = analyzer.analyze(target);
    final doc = _docs[target.key];
    final info = doc == null
        ? analyzed
        : analyzed.copyWith(doc: doc.orElse(analyzed.doc));
    if (known != null) return _again(known, info, target.at);
    // A schema in another file that no component names is named too.
    final hoisted = namedName == null && target.file != _document.main;
    final slot =
        _Slot(
            () {
              if (namedName == null && !hoisted) {
                return types.allocate(
                  _writeName(v, target.key) ?? _pointedName(target) ?? hint,
                );
              }
              final name = namedName ?? _hoistedName(target);
              if (v == View.read) return name;
              return _inputNames[target.key] ?? types.allocate('${name}Input');
            },
            named: namedName != null || hoisted,
            nullable: info.admitsNull,
            // One with no name is lowered as it is inline ([_own]).
            guard: namedName == null && !hoisted,
          )
          ..depth = _classes.length
          ..position = decls.length;
    _slots[key] = slot;
    // A schema that is another (a `$ref`, an `allOf` of one) is its type.
    final type = _lower(
      info.alias?.key == target.key ? info.copyWith(clearAlias: true) : info,
      v,
      slot.named ? slot.name : hint,
      slot,
    );
    return _settle(slot, info, type, target.at);
  }

  /// The name of the write view of the schema whose slots [key] keys, where
  /// its read view has a declaration: `Input` after that.
  String? _writeName(View view, String key) {
    if (view != View.write) return null;
    final decl = _slots['$key|${View.read.name}']?.decl;
    if (decl == null) return null;
    return '${decl.name}Input';
  }

  /// The name of [target], a schema in no named schema of this document,
  /// where a `$ref` reaches it by a JSON Pointer: the pointer's last token
  /// (`#/components/x-parts/Part` is `Part`).
  String? _pointedName(Node target) {
    if (target.file != _document.main ||
        !analyzer.pointedAt.contains(target.key) ||
        _ownerOf(target) != null) {
      return null;
    }
    final pointer = target.pointer;
    final name = pascalCase(
      unescapeToken(pointer.substring(pointer.lastIndexOf('/') + 1)),
    );
    return name.isEmpty ? null : name;
  }

  /// Names of schemas in other files that no component names, by node key.
  final Map<String, String> _hoisted = {};

  /// Property keys in PascalCase, as the names of their types end.
  final Map<String, String> _keyWords = {};

  /// The name of [target], a schema in another file that no component
  /// names: the file's name without its extension (`Order.yaml` is
  /// `Order`), or the last token of the pointer into it (`common.json#/Error`
  /// is `Error`); a taken name gets a number.
  String _hoistedName(Node target) => _hoisted.putIfAbsent(target.key, () {
    final pointer = target.pointer;
    final String raw;
    if (pointer == '#') {
      final segments = target.file.url.pathSegments;
      raw = (segments.isEmpty ? '' : segments.last).replaceFirst(
        RegExp(r'\.(json|ya?ml)$', caseSensitive: false),
        '',
      );
    } else {
      raw = unescapeToken(pointer.substring(pointer.lastIndexOf('/') + 1));
    }
    return types.allocate(pascalCase(raw));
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
    for (var i = known.depth; i < _classes.length; i++) {
      _classes[i].crossed = true;
    }
    return RefType(known.decl ??= AliasDecl(known.name, info.noted, at));
  }

  /// Records [type], what [info] lowered through [slot] is, as the slot's
  /// type: the typedef made for it where there is one, or the class that
  /// holds its value where that typedef would refer to itself, before the
  /// types made inside it.
  DartType _settle(_Slot slot, Info info, DartType type, String at) {
    final decl = slot.decl;
    if (decl is AliasDecl && reaches(type, decl)) {
      final holder = HolderDecl(
        decl.name,
        decl.doc,
        decl.at,
        _nullability(type, false),
      );
      decl
        ..holder = holder
        ..target = RefType(holder);
      slot.decl = holder;
      decls.insert(slot.position, holder);
      slot.type = RefType(holder, nullable: type.nullable);
    } else if (decl is AliasDecl) {
      decl.target = type;
      if (!decls.contains(decl)) decls.add(decl);
      slot.type = RefType(decl, nullable: type.nullable);
    } else if (decl != null) {
      slot.type = type;
    } else if (slot.named) {
      // A type that admits no value (but null) meets no constraint.
      final doc = type is NeverType
          ? info.noted.withConstraints(const {})
          : info.noted;
      final alias = AliasDecl(slot.name, doc, at)..target = type;
      slot.decl = alias;
      decls.add(alias);
      slot.type = RefType(alias, nullable: type.nullable);
    } else {
      slot.type = type;
    }
    return slot.type!;
  }

  /// Unnamed schemas being lowered, in each view: by [Info.meets] where
  /// they are several met, else by identity (`Analyzer.analyze` keeps one
  /// [Info] for each schema).
  final Map<String, _Slot> _openMeets = {};
  final Map<View, Map<Info, _Slot>> _openInfos = {
    View.read: Map.identity(),
    View.write: Map.identity(),
  };

  /// [info] lowered with a guard: reached again inside itself, it refers
  /// to the declaration made for it.
  DartType _guarded(Info info, View view, String hint) {
    final origin = _origin[info] ?? info;
    final meets = origin.meets;
    // A schema as it reads itself (not several met into one, nor one read
    // in another's place) has one type wherever it is reached: inline, or
    // by a `$ref` to it.
    if (meets == null && identical(analyzer.analyzed(origin.node), origin)) {
      final node = origin.node;
      final name = _names[node.key];
      final type = name != null
          ? _viaTarget(node, view, name)
          : _own(origin, info, view, hint);
      return _nullability(type, info.admitsNull);
    }
    final byMeets = '${view.name} $meets';
    final open = _openInfos[view]!;
    final known = meets == null ? open[origin] : _openMeets[byMeets];
    if (known != null) {
      return _nullability(_again(known, info, info.node.at), info.admitsNull);
    }
    final slot =
        _Slot(
            () => types.allocate(hint),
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
    try {
      return _settle(slot, info, _lower(info, view, hint, slot), info.node.at);
    } finally {
      if (meets == null) {
        open.remove(origin);
      } else {
        _openMeets.remove(byMeets);
      }
    }
  }

  /// The type of [info], the schema [origin] (or it without `null`), in
  /// [view]: lowered once in each view it differs in, under the slot a
  /// `$ref` to it reaches too ([_viaTarget]), and named where it is (see
  /// [_lowerOwner]), else after [hint]. Its write view is named after its
  /// read view, where that is lowered: `Input` after it.
  DartType _own(Info origin, Info info, View view, String hint) {
    final node = origin.node;
    _views.see(node);
    final v = view == View.write && differs(node) ? View.write : View.read;
    final cached = analyzer.cacheKey(_document.enter(node));
    final key = '$cached|${v.name}';
    if (!_apart && !_slots.containsKey(key)) _lowerOwner(node, v);
    final known = _slots[key];
    if (known != null) return _again(known, info, node.at);
    final slot =
        _Slot(
            () => types.allocate(_writeName(v, cached) ?? hint),
            named: false,
            nullable: info.admitsNull,
            guard: true,
          )
          ..depth = _classes.length
          ..position = decls.length;
    _slots[key] = slot;
    return _settle(slot, info, _lower(info, v, hint, slot), node.at);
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

  /// Warns of the `contains` of the arrays of [info] no Dart type says, but
  /// those an `unevaluatedItems` around them leaves owed nothing; of a
  /// union, of those of its variants too, which a typedef of it met with
  /// them does not lower.
  void _warnUnsaid(Info info) {
    if (info.union case final union?) {
      for (final v in union.variants) {
        _warnUnsaid(v.info);
      }
    }
    if (info.array case final array?
        when array.unsaid.isNotEmpty && info.effectiveKinds & Kind.array != 0) {
      for (final keyword in array.unsaid) {
        if (!array.said.contains(keyword.key)) analyzer.warnUnsaid(keyword);
      }
    }
  }

  /// Claims [slot] for a declaration named after [hint].
  String _declName(_Slot? slot, String hint) {
    if (slot != null && slot.decl == null) return slot.name;
    return types.allocate(hint);
  }

  DartType _lower(Info info, View view, String hint, _Slot? slot) {
    _warnUnsaid(info);
    final alias = info.alias;
    if (alias != null) {
      final type = _viaTarget(alias, view, hint);
      return _nullability(type, info.admitsNull);
    }
    if (info.isNever) return const NeverType();
    final ref = _sameRef(info, view);
    if (ref != null) {
      final type = _viaTarget(ref, view, hint);
      return _nullability(type, info.admitsNull);
    }
    if (slot == null &&
        (info.object != null || info.array != null || info.union != null)) {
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
        type = _array(info, view, hint, slot);
      case Kind.object:
        type = _object(info, view, hint, slot);
      default:
        if (kinds == Kind.all & ~Kind.nul &&
            !_saysOfObjects(info, view) &&
            !_saysOfArrays(info, view)) {
          type = const AnyType(nullable: false);
        } else {
          type = _kindUnion(info, kinds, view, hint, slot);
        }
    }
    return nullable ? type.asNullable : type;
  }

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
    return analyzer.speculate(() {
      final objects = info.copyWith(
        kinds: Kind.object,
        said: true,
        doc: Doc.none,
      );
      final type = Lowering._apart(this)._object(objects, view, 'Own', null);
      return !sameType(type, const MapType(AnyType()), {});
    });
  }

  /// Whether [info] says of its arrays what a list of any items does not:
  /// the list type of its arrays in [view], lowered apart
  /// ([Lowering._apart]), is not `List<Object?>` (`Untyped`'s contains
  /// beside `unevaluatedItems: false` makes them lists of strings).
  bool _saysOfArrays(Info info, View view) {
    if (info.array == null) return false;
    return analyzer.speculate(() {
      final arrays = info.copyWith(
        kinds: Kind.array,
        said: true,
        doc: Doc.none,
      );
      final type = Lowering._apart(this)._array(arrays, view, 'Own', null);
      return !sameType(type, const ListType(AnyType()), {});
    });
  }

  /// The first of the references met into [info] ([Info.refs]) whose
  /// target's type is, in [view], [info]'s but for `null`: what the other
  /// parts add to it is nothing of that type, so [info] is that reference.
  /// `null` where there is none.
  Node? _sameRef(Info info, View view) {
    if (info.refs.isEmpty) return null;
    final known = _refsOf[view]!;
    if (known.containsKey(info)) return known[info];
    Node? found;
    for (final ref in info.refs) {
      if (_isTargetType(info, ref, view)) {
        found = ref;
        break;
      }
    }
    return known[info] = found;
  }

  /// What [_sameRef] found, by view.
  final Map<View, Map<Info, Node?>> _refsOf = {
    View.read: Map.identity(),
    View.write: Map.identity(),
  };

  /// Whether the type of [info] in [view] is that of the schema [ref] but
  /// for `null`: each lowered apart ([Lowering._apart]), with what that
  /// reads and says taken back. Where [info] is typed wider than it says
  /// (a note at it: the rest of a list closed, its positions differ), it is
  /// not: it is where the note is. Compared again inside the comparison, it
  /// is not.
  bool _isTargetType(Info info, Node ref, View view) {
    final key = '${analyzer.identity(info)} ${ref.key} ${view.name}';
    if (!_comparing.add(key)) return false;
    try {
      return analyzer.speculate(() {
        final apart = Lowering._apart(this);
        final own = apart._lower(
          info.copyWith(refs: const []),
          view,
          'Own',
          null,
        );
        if (_diagnostics.infos.any((d) => d.at == info.node.at)) {
          return false;
        }
        final target = apart._viaTarget(ref, view, 'Target');
        return sameType(own.nonNull, target.nonNull, {});
      });
    } finally {
      _comparing.remove(key);
    }
  }

  /// [type], nullable as [nullable] says.
  DartType _nullability(DartType type, bool nullable) {
    if (nullable) return type.asNullable;
    if (!type.nullable) return type;
    if (type is RefType) {
      final decl = type.decl;
      if (decl is AliasDecl) return _nullability(decl.target, false);
    }
    return type.nonNull;
  }

  DartType _array(Info info, View view, String hint, _Slot? slot) {
    // A multipart body's items are parts; the items of those are not.
    final lower = _parts ? _lowerPart : this.lower;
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
            '${hint}Item',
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
      decls.add(decl);
      // Items are lowered with the class between them and any typedef.
      _classes.add(_Boundary());
      try {
        for (var i = 0; i < count; i++) {
          decl.items.add(lower(infos[i], view, '${hint}Item${i + 1}'));
        }
      } finally {
        _classes.removeLast();
      }
      return RefType(decl);
    }
    final prefix = [
      for (var i = 0; i < count; i++)
        lower(infos[i], view, '${hint}Item${i + 1}'),
    ];
    final rest = closed ? null : itemsType();
    final all = [...prefix, ?rest];
    // A position whose type every other position's is part of types them.
    for (final t in all) {
      if (all.every((u) => admitsAll(t, u))) return ListType(t);
    }
    _diagnostics.info(info.node.at, _differByPosition);
    return const ListType(AnyType());
  }

  static const _differByPosition =
      'a list whose items differ by position is List<Object?> where its '
      'length varies';

  DartType _object(Info info, View view, String hint, _Slot? slot) {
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
    // Which of the keys it has here its counts make required or leave out.
    final counts = object.counted(keys, {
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
      info = info.copyWith(object: object.closedTo(keys.toSet()));
      return _object(info, view, hint, slot);
    }
    // An open object with keys it lacks: a class of no field, which says
    // them, with its other keys.
    final lacking =
        !object.closed &&
        (_keys.forbiddenOf(info).isNotEmpty || absent.isNotEmpty);
    if (keys.isEmpty && !lacking) return _map(info, view, hint);
    final decl = ClassDecl(_declName(slot, hint), info.noted, info.node.at);
    if (slot != null && slot.decl == null) slot.decl = decl;
    decls.add(decl);
    // Fields are lowered with the class between them and any typedef.
    _classes.add(_Boundary());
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
      final property = object.properties[key];
      final Info p;
      if (property != null) {
        p = analyzer.propertyInfo(property);
      } else {
        // A required key without a property: the value additional
        // properties or patterns give it, else any (also where a pattern
        // Dart cannot read may match it).
        p = analyzer.meetNodes(info.node, othersAt(object, key) ?? const []);
      }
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
    // What its decoder checks is known before the types of its fields are:
    // a union among them that it is a variant of reads it.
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
      final propertyHint = '${decl.name}${_keyWords[key] ??= pascalCase(key)}';
      final type = constant != null
          ? _constantType(constant)
          : bytes
          ? _lowerPart(p, view, propertyHint)
          : lower(p, view, propertyHint);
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
        _otherValues(object, view, decl.name, info.node.at, parts: bytes) ??
        (others ? const AnyType() : null);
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

  DartType _constantType(Object? value) => switch (value) {
    String() => const PrimType(Prim.string),
    int() => const PrimType(Prim.integer),
    double() => const PrimType(Prim.number),
    bool() => const PrimType(Prim.boolean),
    _ => const AnyType(nullable: false),
  };

  /// An object without properties: a map of the values its other keys have.
  /// The map [info] admits (its values parts of a multipart body where
  /// [parts] is set).
  DartType _map(Info info, View view, String hint, {bool parts = false}) {
    final object = info.object;
    if (object == null) return const MapType(AnyType());
    if (object.closed) return const MapType(NeverType());
    return MapType(
      _otherValues(object, view, hint, info.node.at, parts: parts) ??
          const AnyType(),
    );
  }

  /// The type of the values of [object]'s keys that no property names, or
  /// `null` where it says nothing of them. Each set of keys
  /// [ObjectKeys.kinds] tells apart that its `propertyNames` admit has the values of the
  /// patterns its keys match, met, and the keys no pattern matches those of
  /// `additionalProperties` (any value without it, none where it is closed
  /// to them); a key whose value no value is is not there. Where Dart does
  /// not read which keys the patterns match, each pattern and
  /// `additionalProperties` gives values. The type every other is part of
  /// is the type; else any value, with a note at [at] where none is any
  /// value.
  DartType? _otherValues(
    ObjectFacet object,
    View view,
    String hint,
    String at, {
    bool parts = false,
  }) {
    final additional = object.additional;
    if (object.closed || (additional == null && object.patterns.isEmpty)) {
      return null;
    }
    DartType value(List<Node> schemas) {
      if (schemas.isEmpty) return const AnyType();
      final info = analyzer.meetNodes(schemas.first, schemas);
      return parts
          ? _lowerPart(info, view, '${hint}Value')
          : lower(info, view, '${hint}Value');
    }

    final others = object.closedBeyondPatterns
        ? null
        : additional ?? const <Node>[];
    final byPattern = <String, List<Node>>{};
    for (final (pattern, s) in object.patterns) {
      (byPattern[pattern] ??= []).add(s);
    }
    final kinds = _keys.kinds(object);
    final valueTypes = <DartType>[
      if (kinds == null) ...[
        if (others != null) value(others),
        for (final schemas in byPattern.values) value(schemas),
      ] else
        for (final (:schemas, :rejecting) in kinds)
          if (rejecting.isEmpty)
            if (schemas.isNotEmpty)
              value(schemas)
            else if (others != null)
              value(others),
    ];
    final some = [
      for (final t in valueTypes)
        if (t != const NeverType()) t,
    ];
    if (some.isEmpty) return const NeverType();
    for (final t in some) {
      if (some.every((u) => admitsAll(t, u))) return t;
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

  DartType _literals(
    Info info,
    List<Object?> literals,
    String hint,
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
    String hint,
    _Slot? slot,
    List<String?>? titles,
  ) {
    final members = NameAllocator();
    final distinct = <Object?>[];
    final names = <String?>[];
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (distinct.any((w) => jsonEquals(v, w))) continue;
      distinct.add(v);
      names.add(titles?[i]);
    }
    final enumValues = [
      for (var i = 0; i < distinct.length; i++)
        EnumValue(
          enumValueName(distinct[i], names[i], i, members),
          distinct[i],
        ),
    ];
    final String valueType;
    if (distinct.every((v) => v is String)) {
      valueType = 'String';
    } else if (distinct.every((v) => v is int)) {
      valueType = 'int';
    } else if (distinct.every((v) => v is num)) {
      valueType = 'num';
    } else if (distinct.every((v) => v is bool)) {
      valueType = 'bool';
    } else {
      valueType = 'Object';
    }
    final decl = EnumDecl(
      _declName(slot, hint),
      doc,
      at,
      enumValues,
      valueType,
    );
    if (slot != null && slot.decl == null) slot.decl = decl;
    decls.add(decl);
    return decl;
  }

  /// A union of the kinds a schema admits (`type: [string, integer]`).
  DartType _kindUnion(
    Info info,
    int kinds,
    View view,
    String hint,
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
        info.copyWith(kinds: part, said: true, doc: Doc.none),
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

  DartType _union(Info info, View view, String hint, _Slot? slot) {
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
    required String hint,
    required _Slot? slot,
    // How a member is lowered where not as elsewhere: as a part of a
    // multipart body, or as such a body.
    DartType Function(Info info, View view, String hint)? lowerMember,
  }) {
    var variants = [
      for (final v in all)
        if (!v.info.isNever) ...ofEachKind(v),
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

    if (exactlyOne) {
      variants = _variants.exclusive(_variants.wholeKindsOut(variants), view);
    }
    final admittingNull = variants.where((v) => v.info.admitsNull).toList();
    // oneOf rejects a null two members admit, where their keywords decide
    // they do (an ignored `if` may reject it).
    final nullable = exactlyOne
        ? admittingNull.isNotEmpty &&
              admittingNull
                      .where(
                        (v) =>
                            analyzer.refuter.acceptsAt(v.member, null) == true,
                      )
                      .length <
                  2
        : admittingNull.isNotEmpty;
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
    // The name each was lowered by, and the declarations made for it.
    final madeBy = <(String, List<Decl>)>[];
    AliasDecl? early;
    if (slot != null && slot.decl == null) {
      final s = slot;
      s.union = () {
        final made = early = AliasDecl(s.name, info.noted, info.node.at);
        loweredSoFar[made] = lowered;
        return made;
      };
    }
    final boundary = _Boundary();
    _classes.add(boundary);
    // A variant of a oneOf or anyOf member is numbered by that member's
    // position; one of several of a kind made of one schema (by counts, by
    // the keys others depend on, a side of if) by its own.
    String kindOf(Variant v) =>
        '${v.member.key} ${v.info.effectiveKinds & ~Kind.nul}';
    final ofKind = <String, int>{};
    for (final v in rest) {
      ofKind.update(kindOf(v), (n) => n + 1, ifAbsent: () => 1);
    }
    try {
      for (var i = 0; i < rest.length; i++) {
        final v = rest[i];
        final vInfo = v.info.admitsNull ? _withoutNullInfo(v.info) : v.info;
        final position = switch (memberAt.firstMatch(v.member.key)) {
          final match? when ofKind[kindOf(v)] == 1 => int.parse(match[1]!),
          _ => i,
        };
        final memberHint = '$hint${variantHint(v, position)}';
        final start = decls.length;
        final type = lowerMember != null
            ? lowerMember(vInfo, view, memberHint)
            : _lower(vInfo, view, memberHint, null);
        lowered.add((v, type.nonNull));
        madeBy.add((memberHint, decls.sublist(start)));
      }
    } finally {
      _classes.removeLast();
      slot?.union = null;
    }
    final referred = early;
    // Values of a kind another member admits whole are that member's.
    final kept = <(Variant, DartType)>[];
    for (final (v, t) in lowered) {
      // A member admitting no value adds none.
      if (t is NeverType) continue;
      // Typedefs of one type are that type.
      final same = kept.indexWhere((k) => unaliased(k.$2) == unaliased(t));
      if (same >= 0) {
        if (kept[same].$2 != t) kept[same] = (kept[same].$1, unaliased(t));
        continue;
      }
      // A tuple's class made for a member that another member's is, item for
      // item, is that class, as the record of their items would be one type.
      if (t case RefType(decl: final TupleDecl made, nullable: false)
          when decls.indexOf(made) >= position &&
              kept.any(
                (k) => switch (k.$2) {
                  RefType(decl: final TupleDecl other) => sameDecl(
                    made,
                    other,
                    {},
                  ),
                  _ => false,
                },
              )) {
        decls.remove(made);
        types.release(made.name);
        continue;
      }
      // In anyOf, a class made for a member that another member's class is,
      // field for field, is that class: no other type refers to it, as it
      // would to itself. (In oneOf, a value both admit is in neither, but
      // the same class does not say the members admit the same values.)
      if (t case RefType(decl: final ClassDecl made, nullable: false)
          when !exactlyOne &&
              decls.indexOf(made) >= position &&
              kept.any(
                (k) => switch (k.$2) {
                  RefType(decl: final ClassDecl other) => sameClass(
                    made,
                    other,
                  ),
                  _ => false,
                },
              )) {
        decls.remove(made);
        continue;
      }
      if (lowered.any((o) => o.$2 != t && subsumes(o.$2, t))) continue;
      // In anyOf, a list of items another list's items are a part of adds
      // none.
      if (!exactlyOne &&
          t is ListType &&
          lowered.any(
            (o) =>
                o.$2 is ListType &&
                o.$2 != t &&
                !admitsAll(t, o.$2) &&
                admitsAll(o.$2, t),
          )) {
        continue;
      }
      // So does a class of objects another member's class admits every one
      // of.
      if (t case RefType(decl: final ClassDecl c, nullable: false)
          when !exactlyOne &&
              lowered.any(
                (o) => switch (o.$2) {
                  RefType(decl: final ClassDecl d) =>
                    d != c && classAdmitsAll(d, c) && !classAdmitsAll(c, d),
                  _ => false,
                },
              )) {
        continue;
      }
      if (v.info.literals != null &&
          lowered.any(
            (o) =>
                o.$2 is PrimType &&
                o.$1.info.literals == null &&
                primAdmitsAll(o.$2 as PrimType, v.info),
          )) {
        // An enum made for it alone, which nothing else holds, is not
        // declared and takes no name.
        if (t case RefType(decl: final EnumDecl made)
            when !_slots.values.any((s) => identical(s.decl, made))) {
          decls.remove(made);
          types.release(made.name);
        }
        continue;
      }
      if (t is AnyType) {
        // A member admitting anything makes the union any value.
        return nullable ? const AnyType() : const AnyType(nullable: false);
      }
      kept.add((v, t));
    }
    if (kept.isEmpty) {
      return nullable ? const NeverType(nullable: true) : const NeverType();
    }
    // The one type left is the union's, but one that would make a typedef
    // refer to itself.
    if (kept.length == 1 && !cyclic(kept.single.$2, referred)) {
      final type = kept.single.$2;
      // A class made for the one member left is the schema's, by its name;
      // the member's constraints are not those of the values of the others,
      // which it holds.
      if (type case RefType(decl: final made)
          when (made is ClassDecl && made.unions.isEmpty ||
                  made is TupleDecl && made.unions.isEmpty) &&
              slot != null &&
              (slot.decl == null || slot.decl == referred) &&
              decls.indexOf(made) >= position) {
        made
          ..name = slot.name
          ..doc = info.noted.orElse(made.doc.withConstraints(const {}));
        slot.decl = made;
        referred?.target = RefType(made);
      }
      // So are the types made inside it.
      final i = lowered.indexWhere((l) => identical(l.$1, kept.single.$1));
      final (lowerHint, inside) = madeBy[i];
      _rename(inside, lowerHint, hint);
      return oneType(nullable ? type.asNullable : type);
    }
    final shapes = [for (final (v, _) in kept) _variants.shape(v.info, view)];
    final names = [for (final (_, t) in kept) typeWord(t)];
    // Written out with bytes, a union is not that of its members elsewhere.
    final structural =
        lowerMember == null &&
        referred == null &&
        !boundary.crossed &&
        (slot == null || slot.guard) &&
        discriminator == null &&
        names.every((n) => n != null) &&
        kept.every((k) => k.$1.info.alias != null || k.$2 is PrimType);
    // Of members of kinds apart, one admits a value at most: oneOf and
    // anyOf are the same union then, in any order.
    // Numbers are of one kind: `1` is an int and a double.
    final prims = [
      for (final (_, t) in kept)
        if (t is PrimType) t.prim,
    ];
    final apart =
        prims.length == kept.length &&
        prims.toSet().length == prims.length &&
        prims
                .where(
                  (p) =>
                      p == Prim.integer || p == Prim.number || p == Prim.float,
                )
                .length <=
            1;
    // Shared, such a union is one of them.
    if (structural && apart) exactlyOne = true;
    final key = !structural
        ? null
        : apart
        ? '${([...names.map((n) => n!)]..sort()).join('|')}|${view.name}|apart'
        : '${names.join('|')}|${view.name}|$exactlyOne';
    if (key != null) {
      final known = _structural[key];
      if (known != null) {
        final type = RefType(known);
        return nullable ? type.asNullable : type;
      }
    }
    final decl = UnionDecl(
      referred?.name ??
          (structural
              ? types.allocate(names.map((n) => n!).join('Or'))
              : _declName(slot, hint)),
      info.noted,
      info.node.at,
      exactlyOne: exactlyOne,
    );
    if (slot != null &&
        (slot.decl == null || slot.decl == referred) &&
        !structural) {
      slot.decl = decl;
    }
    // What refers to the union inside it refers to its declaration.
    referred?.target = RefType(decl);
    if (key != null) _structural[key] = decl;
    decls.insert(position, decl);
    decl.exactlyOne = exactlyOne;
    decl.discriminator = discriminator?.propertyName;
    final variantNames = NameAllocator();
    final made = <VariantDecl>[];
    for (var i = 0; i < kept.length; i++) {
      final (v, type) = kept[i];
      // A class, tuple's class, enum or union implements the union itself,
      // once.
      final implementing = switch (type) {
        RefType(nullable: false, decl: ClassDecl(:final unions)) ||
        RefType(nullable: false, decl: TupleDecl(:final unions)) ||
        RefType(nullable: false, decl: EnumDecl(:final unions)) ||
        RefType(
          nullable: false,
          decl: UnionDecl(:final unions),
        ) when !unions.contains(decl) && type.decl != decl => unions,
        _ => null,
      };
      final direct = implementing != null;
      final word = names[i];
      final variantName = direct
          ? (type as RefType).decl.name
          : types.allocate(
              // A list or map of the union's own type is named by it alone
              // (`JsonList`).
              word != null && type is! RefType && namedAfter(word, decl.name)
                  ? word
                  : '${decl.name}${word ?? variantNames.allocate('Variant${i + 1}')}',
            );
      implementing?.add(decl);
      made.add(
        VariantDecl(
          name: variantName,
          type: type,
          shape: switch (type) {
            RefType(decl: ClassDecl(:final shape)) when direct => shape,
            RefType(decl: UnionDecl(:final variants)) when direct =>
              commonShape([for (final w in variants) w.shape]),
            _ => shapes[i],
          },
          at: v.member.at,
          direct: direct,
          discriminatorValues: _variants.discriminatorValues(discriminator, v),
          discriminatorDefault: _variants.namesMember(
            discriminator?.defaultMapping,
            v,
          ),
        ),
      );
    }
    decl.variants.addAll(made);
    decl.decodeOrder = bySpecificity(made);
    if (exactlyOne) _variants.warnAlike(made);
    final type = RefType(decl);
    return nullable ? type.asNullable : type;
  }

  /// The declarations of [made] named after [from], the name a member of a
  /// union was lowered by, named after [to] instead, the union's: of the
  /// member the union is left with, the types made inside it are the
  /// schema's (design: 宣言の順序と名前). So are the variants of the
  /// unions among them. ([from] is [to] and a variant's word after it.)
  void _rename(List<Decl> made, String from, String to) {
    String renamed(String name) =>
        types.allocate('$to${name.substring(from.length)}');
    for (final d in made) {
      if (d.name.startsWith(from)) d.name = renamed(d.name);
    }
    for (final d in made) {
      if (d is! UnionDecl) continue;
      for (final v in d.variants) {
        if (v.direct) {
          v.name = (v.type as RefType).decl.name;
        } else if (v.name.startsWith(from)) {
          v.name = renamed(v.name);
        }
      }
    }
  }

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
