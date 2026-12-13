/// Stage 1 → Stage 2: Dart types and declarations for schemas.
library;

import '../diagnostics.dart';
import '../loader/document.dart';
import '../loader/pointer.dart';
import 'analyzer.dart';
import 'name_allocator.dart';
import 'nominal_ir.dart';
import 'patterns.dart';
import 'semantics_ir.dart';
import 'value_sets.dart';

/// Which way a value goes: what the API sends (`read`) or what is sent to
/// it (`write`, which leaves out `readOnly` properties and keeps
/// `writeOnly` ones).
enum View {
  /// What the API sends: responses.
  read,

  /// What is sent to the API: requests.
  write,
}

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
  new(
    this.analyzer,
    this.types, {
    required this.omittable,
    this.reservedFields = reservedMembers,
  }) : _apart = false,
       _comparing = {};

  /// A lowering of [real]'s schemas apart from it, for [_isTargetType]:
  /// with its names, and none of its declarations.
  new _apart(Lowering real)
    : analyzer = real.analyzer,
      types = NameAllocator(),
      omittable = real.omittable,
      reservedFields = real.reservedFields,
      _apart = true,
      _comparing = real._comparing {
    _names.addAll(real._names);
    _namedNodes.addAll(real._namedNodes);
    _inputNames.addAll(real._inputNames);
    _docs.addAll(real._docs);
    _differs.addAll(real._differs);
  }

  /// Whether it lowers apart ([Lowering._apart]): the schemas a schema is
  /// in are not lowered first, as no name it makes is kept.
  final bool _apart;

  /// The comparisons [_isTargetType] is making, as keys.
  final Set<String> _comparing;

  /// The analyzer.
  final Analyzer analyzer;

  /// Type names.
  final NameAllocator types;

  /// Whether an optional nullable property is `Omittable<T?>`.
  final bool omittable;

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

  final Map<String, bool> _differs = {};
  final Map<String, (bool, Set<String>)> _scans = {};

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
  bool differs(Node node) {
    final known = _differs[node.key];
    if (known != null) return known;
    // Every named schema reachable from here, and what each refers to.
    final reach = <String, (bool, Set<String>)>{};
    final nodes = <String, Node>{node.key: node};
    final queue = [node];
    while (queue.isNotEmpty) {
      final n = queue.removeLast();
      if (reach.containsKey(n.key) || _differs.containsKey(n.key)) continue;
      final scan = _scanNode(n);
      reach[n.key] = scan;
      for (final key in scan.$2) {
        if (!reach.containsKey(key) && !_differs.containsKey(key)) {
          queue.add(_nodeOf[key]!);
          nodes[key] = _nodeOf[key]!;
        }
      }
    }
    final result = {
      for (final entry in reach.entries) entry.key: entry.value.$1,
    };
    bool of(String key) => result[key] ?? _differs[key] ?? false;
    var changed = true;
    while (changed) {
      changed = false;
      for (final entry in reach.entries) {
        if (result[entry.key]!) continue;
        if (entry.value.$2.any(of)) {
          result[entry.key] = true;
          changed = true;
        }
      }
    }
    _differs.addAll(result);
    return _differs[node.key]!;
  }

  final Map<String, Node> _nodeOf = {};

  /// Whether the schema has a `readOnly` / `writeOnly` property itself, and
  /// the schemas it refers to; of what admits no value, neither.
  (bool, Set<String>) _scanNode(Node node) => _scans.putIfAbsent(node.key, () {
    final refs = <String>{};
    var direct = false;
    // Schemas met into one inside themselves are scanned once.
    final scanned = Set<Info>.identity();
    final scannedMeets = <String>{};
    void scan(Info info, {bool top = false}) {
      // What admits no value is `Never` in either view.
      if (info.isNever) return;
      final alias = info.alias;
      if (alias != null && !top) {
        refs.add(alias.key);
        _nodeOf[alias.key] = alias;
        return;
      }
      final meets = info.meets;
      if (meets == null ? !scanned.add(info) : !scannedMeets.add(meets)) {
        return;
      }
      final object = info.object;
      if (object != null) {
        for (final MapEntry(:key, value: property)
            in object.properties.entries) {
          final p = analyzer.propertyInfo(property);
          if (_omits(object, key, p, View.read) ||
              _omits(object, key, p, View.write)) {
            direct = true;
          }
          scan(p);
        }
        if (_othersTyped(object)) {
          for (final s in object.additional ?? const <Node>[]) {
            scan(analyzer.analyze(s));
          }
          for (final (_, s) in object.patterns) {
            scan(analyzer.analyze(s));
          }
        }
      }
      final array = info.array;
      if (array != null) {
        for (final s in array.items) {
          scan(analyzer.analyze(s));
        }
        for (final item in array.prefix) {
          for (final s in item) {
            scan(analyzer.analyze(s));
          }
        }
      }
      final union = info.union;
      if (union != null) {
        for (final v in union.variants) {
          scan(v.info);
        }
      }
    }

    scan(analyzer.analyze(node), top: true);
    return (direct, refs);
  });

  /// Whether the values of [object]'s keys that no property names are in
  /// its type: not where it has none, nor where one of them may be any
  /// value, which makes them all `Object?` ([_otherValues]).
  bool _othersTyped(ObjectFacet object) {
    if (object.closed) return false;
    final additional = object.additional;
    if (object.closedBeyondPatterns ||
        (additional != null && additional.isNotEmpty)) {
      return true;
    }
    final kinds = _keyKinds(object);
    return kinds != null &&
        !kinds.any((k) => k.rejecting.isEmpty && k.schemas.isEmpty);
  }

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
        union.variants.any((v) => _bodyHasBytes(v.info, view))) {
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
        _item(target, array, array.prefix[i], i),
      if (array.items.isNotEmpty) _item(target, array, array.items, null),
    ].any(_isBinary)) {
      return lower(info, view, hint);
    }
    _parts = true;
    return _nullability(_array(target, view, hint, null), info.admitsNull);
  }

  /// Whether the next [_array] lowers its items as parts ([_lowerPart]).
  bool _parts = false;

  /// Whether [info], a multipart body or a member of one, is an object with
  /// a part in [view] that has bytes.
  bool _bodyHasBytes(Info info, View view) {
    final target = info.alias == null ? info : analyzer.analyze(info.alias!);
    return target.object != null &&
        target.effectiveKinds & ~Kind.nul == Kind.object &&
        _partsHaveBytes(target, _keysInView(target, view));
  }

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
    final keys = _keysInView(target, view);
    if (!_partsHaveBytes(target, keys)) return lower(info, view, hint);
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
  bool isBinary(Info info) => _isBinary(info);

  /// Whether a part of the object [info] (the property of one of [keys],
  /// or another key's) has bytes.
  bool _partsHaveBytes(Info info, List<String> keys) {
    final object = info.object!;
    for (final key in keys) {
      final property = object.properties[key];
      if (property != null && _hasBytes(analyzer.propertyInfo(property))) {
        return true;
      }
    }
    final additional = object.additional;
    if (additional != null &&
        additional.isNotEmpty &&
        _hasBytes(analyzer.meetNodes(additional.first, additional))) {
      return true;
    }
    return object.patterns.any((p) => _hasBytes(analyzer.analyze(p.$2)));
  }

  /// Whether [info] as a part has bytes: binary content, a list of it, or a
  /// union with a member that has. (A union that is its own member, which
  /// no Dart type says, is an error before.)
  bool _hasBytes(Info info) {
    if (_isBinary(info) || _isBinaryList(info)) return true;
    final target = info.alias == null ? info : analyzer.analyze(info.alias!);
    final union = target.union;
    if (union == null) return false;
    return union.variants.any((v) => _hasBytes(v.info));
  }

  /// The type of [p] as a part of a multipart body: bytes where it is binary
  /// content, a list of bytes for a list of it; a union with a member that
  /// has bytes is written out here with them. Any other part (an object
  /// part is JSON text) is as elsewhere.
  DartType _lowerPart(Info p, View view, String hint) {
    if (_isBinary(p)) {
      return p.admitsNull ? const BytesType(nullable: true) : const BytesType();
    }
    if (_isBinaryList(p)) {
      return ListType(const BytesType(), nullable: p.admitsNull);
    }
    final target = p.alias == null
        ? p
        : analyzer.analyze(p.alias!).copyWith(clearAlias: true);
    final union = target.union;
    if (union != null && _hasBytes(p)) {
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
    _nodeOf[target.key] = target;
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
    if (decl is AliasDecl && _reaches(type, decl)) {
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
    _nodeOf[node.key] = node;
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
      return !_sameType(type, const MapType(AnyType()), {});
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
      return !_sameType(type, const ListType(AnyType()), {});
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
        return _sameType(own.nonNull, target.nonNull, {});
      });
    } finally {
      _comparing.remove(key);
    }
  }

  /// Whether [a] and [b] are one Dart type: a typedef as the type it names,
  /// declarations alike member for member and variant for variant (their
  /// names aside). [assumed] holds the declarations taken to be alike while
  /// they are compared: compared again inside themselves, they are.
  static bool _sameType(DartType a, DartType b, Set<(Decl, Decl)> assumed) {
    final x = _unaliased(a);
    final y = _unaliased(b);
    if (x.nullable != y.nullable) return false;
    return switch ((x, y)) {
      (AnyType(), AnyType()) ||
      (NeverType(), NeverType()) ||
      (BytesType(), BytesType()) => true,
      (PrimType(prim: final p), PrimType(prim: final q)) => p == q,
      (ListType(item: final p), ListType(item: final q)) ||
      (
        MapType(value: final p),
        MapType(value: final q),
      ) => _sameType(p, q, assumed),
      (RefType(decl: final p), RefType(decl: final q)) => _sameDecl(
        p,
        q,
        assumed,
      ),
      _ => false,
    };
  }

  static bool _sameTypes(
    List<DartType> a,
    List<DartType> b,
    Set<(Decl, Decl)> assumed,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_sameType(a[i], b[i], assumed)) return false;
    }
    return true;
  }

  /// [type], a typedef as the type it names, where that is known.
  static DartType _unaliased(DartType type) {
    var t = type;
    while (true) {
      if (t case RefType(decl: final AliasDecl alias, :final nullable)
          when alias.settled) {
        t = nullable ? alias.target.asNullable : alias.target.nonNull;
      } else {
        return t;
      }
    }
  }

  /// Whether [a] and [b] are alike, as [_sameType] says.
  static bool _sameDecl(Decl a, Decl b, Set<(Decl, Decl)> assumed) {
    if (identical(a, b)) return true;
    if (!assumed.add((a, b))) return true;
    switch ((a, b)) {
      case (final ClassDecl p, final ClassDecl q):
        if (p.fields.length != q.fields.length ||
            !_sameShape(p.shape, q.shape)) {
          return false;
        }
        final (x, y) = (p.additional, q.additional);
        if (x == null || y == null ? x != y : !_sameType(x, y, assumed)) {
          return false;
        }
        for (var i = 0; i < p.fields.length; i++) {
          final f = p.fields[i];
          final g = q.fields[i];
          if (f.json != g.json ||
              f.name != g.name ||
              f.presence != g.presence ||
              f.hasConstant != g.hasConstant ||
              !jsonEquals(f.constant, g.constant) ||
              !_sameType(f.type, g.type, assumed)) {
            return false;
          }
        }
        return true;
      case (final EnumDecl p, final EnumDecl q):
        if (p.valueType != q.valueType || p.values.length != q.values.length) {
          return false;
        }
        for (var i = 0; i < p.values.length; i++) {
          if (p.values[i].name != q.values[i].name ||
              !jsonEquals(p.values[i].json, q.values[i].json)) {
            return false;
          }
        }
        return true;
      case (final UnionDecl p, final UnionDecl q):
        if (p.exactlyOne != q.exactlyOne ||
            p.discriminator != q.discriminator ||
            p.variants.length != q.variants.length) {
          return false;
        }
        for (var i = 0; i < p.variants.length; i++) {
          final v = p.variants[i];
          final w = q.variants[i];
          if (v.direct != w.direct ||
              !_sameShape(v.shape, w.shape) ||
              !jsonEquals(v.discriminatorValues, w.discriminatorValues) ||
              v.discriminatorDefault != w.discriminatorDefault ||
              !_sameType(v.type, w.type, assumed)) {
            return false;
          }
        }
        return true;
      case (final TupleDecl p, final TupleDecl q):
        return _sameTypes(p.items, q.items, assumed);
      default:
        return false;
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
      final matched = _matchedOne(info, facet);
      if (matched == null) return const NeverType();
      facet = matched;
    }
    final array = facet;
    DartType itemsType() =>
        array.items.isEmpty && array.within.isEmpty && array.anyOf.isEmpty
        ? const AnyType()
        : lower(_item(info, array, array.items, null), view, '${hint}Item');
    // No item is past maxItems, nor at a position that admits no value:
    // prefixItems they end are cut there.
    final max = array.maxItems;
    var count = max != null && max < array.prefix.length
        ? max
        : array.prefix.length;
    var closed = array.closed || (max != null && max <= array.prefix.length);
    final infos = [
      for (var i = 0; i < count; i++) _item(info, array, array.prefix[i], i),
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
      if (all.every((u) => _admitsAll(t, u))) return ListType(t);
    }
    _diagnostics.info(info.node.at, _differByPosition);
    return const ListType(AnyType());
  }

  static const _differByPosition =
      'a list whose items differ by position is List<Object?> where its '
      'length varies';

  /// The item at [index] of [info]'s arrays ([array]), of [schemas]: the
  /// items past the prefix where [index] is `null`. Within what its
  /// `maxContains: 0` leaves, where a Dart type says it, else with a
  /// warning.
  Info _item(Info info, ArrayFacet array, List<Node> schemas, int? index) {
    var item = analyzer.meetNodes(
      schemas.isEmpty ? info.node : schemas.first,
      schemas,
    );
    for (final within in array.within) {
      if (index != null && index < within.from) continue;
      final left = analyzer.restrict(item, within.values);
      if (left == null) {
        _diagnostics.warn(
          within.at,
          'contains is ignored: Dart has no type for the items it does not '
          'admit',
        );
        continue;
      }
      if (identical(left, item)) continue;
      // The same restriction of the same schema is one schema, reached
      // again inside itself.
      item = left.copyWith(
        meets: '${analyzer.identity(item)} without ${within.at}',
      );
    }
    for (final any in array.anyOf) {
      if (index != null && index < any.from) continue;
      item = analyzer.anyOfItem(info.node, item, any.alternatives);
    }
    return item;
  }

  /// [array], [info]'s, where an item at least matches each of its
  /// `contains` (kanagata's `matchedOne`): the tuple of the one place such
  /// an item can be at, where its tuple is closed and there is one; `null`
  /// where there is none, which no array is. Where it is at one of several,
  /// which no Dart type says, that `contains` is ignored, with a warning.
  ArrayFacet? _matchedOne(Info info, ArrayFacet array) {
    var current = ArrayFacet(
      items: array.items,
      prefix: array.prefix,
      closed: array.closed,
      anyOf: array.anyOf,
      minItems: array.minItems,
      maxItems: array.maxItems,
      within: array.within,
      matchless: array.matchless,
    );
    for (final c in array.contains) {
      final next = _oneMatch(info, current, c);
      if (next == null) return null;
      if (identical(next, current)) {
        _diagnostics.warn(
          c.at,
          'contains is ignored: a Dart list does not say which items match',
        );
        continue;
      }
      current = next;
    }
    return current;
  }

  /// [array] with an item matching [contains] at the one place it can be
  /// at: [array] itself where it can be at several, `null` where at none.
  ArrayFacet? _oneMatch(Info info, ArrayFacet array, Node contains) {
    final p = array.prefix.length;
    final max = array.maxItems;
    // The most items of the closed tuple: a list with a `contains` here has
    // a bound (`Analyzer._contains`), which meets and evaluations keep.
    final n = array.closed && (max == null || p < max) ? p : max!;
    final min = array.minItems ?? 0;
    final from = min > 1 ? min : 1;
    if (n < from) return null;
    final matched = analyzer.analyze(contains);
    bool admits(List<Node> schemas, int i) => !analyzer.meet(contains, [
      _item(info, array, schemas, i),
      matched,
    ]).isNever;
    final inPrefix = n < p ? n : p;
    final places = [
      for (var i = 0; i < inPrefix; i++) admits(array.prefix[i], i),
    ];
    final rest = n > p && admits(array.items, p);
    final first = places.indexOf(true);
    final f = first >= 0 ? first : (rest ? p : -1);
    if (f < 0) return null;
    final count = places.where((x) => x).length + (rest ? n - p : 0);
    final length = from > f + 1 ? from : f + 1;
    if (n != length || count != 1) return array;
    if (p == 0) {
      // Of one item, of items alike: a list of them.
      return ArrayFacet(
        items: [...array.items, contains],
        anyOf: array.anyOf,
        minItems: 1,
        maxItems: 1,
        within: array.within,
      );
    }
    return ArrayFacet(
      prefix: [
        for (var i = 0; i < n; i++)
          [...(i < p ? array.prefix[i] : array.items), if (i == f) contains],
      ],
      closed: true,
      anyOf: array.anyOf,
      minItems: n,
      maxItems: n,
      within: array.within,
    );
  }

  DartType _object(Info info, View view, String hint, _Slot? slot) {
    if (info.object == null) return _map(info, view, hint);
    // What a case of its counts is: it, with the keys the case says.
    final whole = info;
    // The keys its propertyNames admits: no others where it lists them.
    final named = _named(info.object!);
    if (named == null) return const NeverType();
    if (!identical(named.object, info.object)) {
      info = info.copyWith(object: named.object);
    }
    final object = info.object!;
    var keys = [
      ..._keysInView(info, view),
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
    _warnNames(object);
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
        (_forbiddenKeys(info).isNotEmpty || absent.isNotEmpty);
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

  /// [object] with what its `propertyNames` says of keys: closed to the
  /// keys they list (`listed`, those without a property among them), and
  /// without those they leave out of any string; `null` where no object
  /// meets it (a key it requires is none of those).
  ({ObjectFacet object, List<String> listed})? _named(ObjectFacet object) {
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
        for (final key in {...object.properties.keys, ...object.required}) {
          if (analyzer.refuter.acceptsAt(node, key) == false) out.add(key);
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
    final refuter = analyzer.refuter;
    final keys = names.keys.where((k) => refuter.saysIn(names, k)).toList();
    final n = names['not'];
    if (!keys.contains('not') ||
        !keys.every((k) => k == 'not' || k == 'type') ||
        (keys.contains('type') && names['type'] != 'string') ||
        n is! Map<String, Object?>) {
      return null;
    }
    final asked = n.keys.where((k) => refuter.saysIn(n, k)).toList();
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

  /// Warns of each `propertyNames` of [object] that does not list the keys
  /// it admits ([_keysAdmitted]) and leaves out keys [object] admits
  /// otherwise, which no Dart map, keyed by any string, says: some of a set
  /// of keys [_keyKinds] tells apart with a value there, or any where it
  /// does not read which keys it admits.
  void _warnNames(ObjectFacet object) {
    if (object.closed) return;
    final kinds = _keyKinds(object);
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
      _diagnostics.warn(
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
            .where((k) => analyzer.refuter.saysIn(m, k))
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
  List<({List<Node> schemas, List<Node> rejecting})>? _keyKinds(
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
        if (analyzer.refuter.acceptsAt(node, text) != false) text,
    ];
  }

  /// The keys of the object in [view]: its properties, and keys it requires
  /// without a property.
  List<String> _keysInView(Info info, View view) {
    final object = info.object!;
    final forbidden = _forbiddenKeys(info);
    final keys = <String>[];
    for (final entry in object.properties.entries) {
      if (forbidden.contains(entry.key)) continue;
      final p = analyzer.propertyInfo(entry.value);
      if (_omits(object, entry.key, p, view)) continue;
      keys.add(entry.key);
    }
    for (final key in object.required) {
      if (!object.properties.containsKey(key)) keys.add(key);
    }
    return keys;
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
        p = analyzer.meetNodes(
          info.node,
          Analyzer.othersAt(object, key) ?? const [],
        );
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
    final lacking = {..._forbiddenKeys(info), ...absent};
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
      } else if (nullable && omittable) {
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

  /// Whether [p] is binary content (`format: binary` strings).
  bool _isBinary(Info p) {
    final info = p.alias == null ? p : analyzer.analyze(p.alias!);
    return (info.binary || p.binary) &&
        info.effectiveKinds & ~Kind.nul == Kind.string;
  }

  /// Whether [p] is an array of binary content.
  bool _isBinaryList(Info p) {
    final info = p.alias == null ? p : analyzer.analyze(p.alias!);
    final array = info.array;
    if (array == null ||
        info.effectiveKinds & ~Kind.nul != Kind.array ||
        array.items.isEmpty ||
        array.prefix.isNotEmpty) {
      return false;
    }
    return _isBinary(analyzer.meetNodes(array.items.first, array.items));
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
  /// `null` where it says nothing of them. Each set of keys [_keyKinds]
  /// tells apart that its `propertyNames` admit has the values of the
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
    final kinds = _keyKinds(object);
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
      if (some.every((u) => _admitsAll(t, u))) return t;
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
          _enumValueName(distinct[i], names[i], i, members),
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

  static String _enumValueName(
    Object? value,
    String? title,
    int index,
    NameAllocator members,
  ) {
    String raw;
    if (title != null && words(title).isNotEmpty) {
      raw = title;
    } else {
      raw = switch (value) {
        String() => value,
        int() => value < 0 ? 'minus${-value}' : '$value',
        double() => (value < 0 ? 'minus${-value}' : '$value').replaceAll(
          '.',
          '_',
        ),
        bool() => '$value',
        _ => 'value${index + 1}',
      };
    }
    if (value is double && title == null) {
      final name = '\$$raw'.replaceFirst(r'$minus', 'minus');
      return members.allocate(name);
    }
    return memberName(raw, members, reserved: reservedEnumValues);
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

  /// Whether classes [a] and [b], two, are the same but for their names: the
  /// same fields of the same types, other values, and keys decoding checks.
  static bool _sameClass(ClassDecl a, ClassDecl b) {
    if (a.fields.length != b.fields.length || a.additional != b.additional) {
      return false;
    }
    for (var i = 0; i < a.fields.length; i++) {
      final f = a.fields[i];
      final g = b.fields[i];
      if (f.json != g.json ||
          f.name != g.name ||
          f.type != g.type ||
          f.presence != g.presence ||
          f.hasConstant != g.hasConstant ||
          !jsonEquals(f.constant, g.constant)) {
        return false;
      }
    }
    return _sameShape(a.shape, b.shape);
  }

  /// Whether decoding checks the same of a value by [s] and by [t].
  static bool _sameShape(DecodeShape s, DecodeShape t) {
    bool sameSet(Set<String>? x, Set<String>? y) => x == null
        ? y == null
        : y != null && x.length == y.length && x.containsAll(y);
    return s.kinds == t.kinds &&
        sameSet(s.required, t.required) &&
        sameSet(s.allowed, t.allowed) &&
        sameSet(s.forbidden, t.forbidden) &&
        jsonEquals(s.fixed, t.fixed) &&
        (s.literals == null
            ? t.literals == null
            : t.literals != null && jsonEquals(s.literals, t.literals));
  }

  /// [variants] of a `oneOf`, without the values of a kind two of its
  /// members admit every value of: oneOf admits a value only one member
  /// admits, so each is in neither (of
  /// `oneOf: [{required: [a]}, {required: [b]}]`, no string). A member
  /// admits every value of a kind where none of its keywords asks anything
  /// of it (`Refuter.admitsEveryOf`).
  List<Variant> _wholeKindsOut(List<Variant> variants) {
    var out = 0;
    for (final kind in const [
      Kind.object,
      Kind.array,
      Kind.string,
      Kind.number,
      Kind.boolean,
    ]) {
      final whole = <String>{
        for (final v in variants)
          if (analyzer.refuter.admitsEveryOf(v.member, kind)) v.member.key,
      };
      if (whole.length > 1) out |= kind;
    }
    if (out == 0) return variants;
    return [
      for (final v in variants)
        if (v.info.effectiveKinds & ~out != 0)
          if (v.info.effectiveKinds & out == 0)
            v
          // A member not split by kind (a reference, a union) loses them:
          // whole kinds, which a Dart type says.
          else
            Variant(
              v.member,
              analyzer.restrict(v.info, ValueSet(kinds: Kind.all & ~out))!,
              keys: v.keys,
            ),
    ];
  }

  /// [v], a member of a union, as a member of each kind it admits where it
  /// admits several and is no union nor named schema: a value is of one
  /// kind, so they admit none in common. `null` is a member of its own.
  static List<Variant> _ofEachKind(Variant v) {
    final info = v.info;
    if (info.union != null || info.alias != null || info.literals != null) {
      return [v];
    }
    final effective = info.effectiveKinds;
    final kinds = effective & ~Kind.nul;
    // Of every kind, it is any value but where it says what its objects or
    // arrays are.
    if (kinds == Kind.all & ~Kind.nul &&
        (info.object?.isEmpty ?? true) &&
        info.array == null) {
      return [v];
    }
    final parts = [
      for (final k in const [
        Kind.object,
        Kind.array,
        Kind.string,
        Kind.number,
        Kind.boolean,
      ])
        if (kinds & k != 0) kinds & k,
    ];
    // null is a part of its own, which a oneOf keeps where it leaves out the
    // others.
    if (effective & Kind.nul != 0) parts.add(Kind.nul);
    if (parts.length < 2) return [v];
    return [
      for (var i = 0; i < parts.length; i++)
        Variant(
          v.member,
          info.copyWith(kinds: parts[i], said: true),
          keys: parts[i] == Kind.object ? v.keys : null,
        ),
    ];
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
        if (!v.info.isNever) ..._ofEachKind(v),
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

    if (exactlyOne) variants = _exclusive(_wholeKindsOut(variants), view);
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
        _soFar[made] = lowered;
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
        final position = switch (_memberAt.firstMatch(v.member.key)) {
          final match? when ofKind[kindOf(v)] == 1 => int.parse(match[1]!),
          _ => i,
        };
        final variantHint = '$hint${_variantHint(v, position)}';
        final start = decls.length;
        final type = lowerMember != null
            ? lowerMember(vInfo, view, variantHint)
            : _lower(vInfo, view, variantHint, null);
        lowered.add((v, type.nonNull));
        madeBy.add((variantHint, decls.sublist(start)));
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
      final same = kept.indexWhere((k) => _unaliased(k.$2) == _unaliased(t));
      if (same >= 0) {
        if (kept[same].$2 != t) kept[same] = (kept[same].$1, _unaliased(t));
        continue;
      }
      // A tuple's class made for a member that another member's is, item for
      // item, is that class, as the record of their items would be one type.
      if (t case RefType(decl: final TupleDecl made, nullable: false)
          when decls.indexOf(made) >= position &&
              kept.any(
                (k) => switch (k.$2) {
                  RefType(decl: final TupleDecl other) => _sameDecl(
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
                  RefType(decl: final ClassDecl other) => _sameClass(
                    made,
                    other,
                  ),
                  _ => false,
                },
              )) {
        decls.remove(made);
        continue;
      }
      if (lowered.any((o) => o.$2 != t && _subsumes(o.$2, t))) continue;
      // In anyOf, a list of items another list's items are a part of adds
      // none.
      if (!exactlyOne &&
          t is ListType &&
          lowered.any(
            (o) =>
                o.$2 is ListType &&
                o.$2 != t &&
                !_admitsAll(t, o.$2) &&
                _admitsAll(o.$2, t),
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
                    d != c && _classAdmitsAll(d, c) && !_classAdmitsAll(c, d),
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
                _primAdmitsAll(o.$2 as PrimType, v.info),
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
    if (kept.length == 1 && !_cyclic(kept.single.$2, referred)) {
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
    final shapes = [for (final (v, _) in kept) _shape(v.info, view)];
    final names = [for (final (_, t) in kept) _typeWord(t)];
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
              word != null && type is! RefType && _namedAfter(word, decl.name)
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
              _commonShape([for (final w in variants) w.shape]),
            _ => shapes[i],
          },
          at: v.member.at,
          direct: direct,
          discriminatorValues: _discriminatorValues(discriminator, v),
          discriminatorDefault: _namesMember(discriminator?.defaultMapping, v),
        ),
      );
    }
    decl.variants.addAll(made);
    decl.decodeOrder = _bySpecificity(made);
    if (exactlyOne) _warnAlike(decl, made);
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

  /// Whether the type [a] admits every value of [b], another: `num` every
  /// `int` and `double`, a list of any items every list and tuple, and the
  /// empty list is a list of any items; so for maps, and a map of any values
  /// every object a class is.
  static bool _subsumes(DartType a, DartType b) => switch ((a, b)) {
    (PrimType(prim: Prim.number), PrimType(prim: Prim.integer || Prim.float)) =>
      true,
    (
      ListType(item: AnyType(nullable: true)),
      ListType() || RefType(decl: TupleDecl(), nullable: false),
    ) =>
      true,
    (MapType(value: AnyType(nullable: true)), MapType()) => true,
    (
      MapType(value: AnyType(nullable: true)),
      RefType(decl: ClassDecl(), nullable: false),
    ) =>
      true,
    (ListType(), ListType()) ||
    (MapType(), MapType()) => _emptyOnly(b) && !_emptyOnly(a),
    _ => false,
  };

  /// Whether every object the class [b] decodes, the class [a] decodes too,
  /// field for field: the keys [a] requires, fixes, admits and leaves out
  /// are so in [b] ([DecodeShape.within]), [a] has a field for each of
  /// [b]'s, and each key [b] admits has a value [a] admits there
  /// ([_admitsAll]).
  static bool _classAdmitsAll(ClassDecl a, ClassDecl b) {
    if (!b.shape.within(a.shape)) return false;
    if (!b.fields.every((g) => a.fields.any((f) => f.json == g.json))) {
      return false;
    }
    final bAllowed = b.shape.allowed;
    // The values of the keys [b] has no field for, where it admits them.
    final bOthers = bAllowed == null ? b.additional ?? const AnyType() : null;
    for (final f in a.fields) {
      final g = b.fields.where((g) => g.json == f.json).firstOrNull;
      if (g != null) {
        if (!_admitsAll(f.type, g.type)) return false;
      } else if (!b.shape.forbidden.contains(f.json) &&
          (bAllowed == null || bAllowed.contains(f.json)) &&
          (bOthers == null || !_admitsAll(f.type, bOthers))) {
        return false;
      }
    }
    return bOthers == null ||
        _admitsAll(a.additional ?? const AnyType(), bOthers);
  }

  /// The members a union lowered has, with their types, by the typedef
  /// made for what refers to it inside it: it admits what they admit.
  static final Expando<List<(Variant, DartType)>> _soFar = Expando();

  /// Whether [type], as the type of the typedef [own] (made for a union
  /// being lowered, if one is), makes a typedef refer to itself: it refers,
  /// but through a declaration, to [own] or to the typedef of a schema being
  /// lowered, whose type is not known yet. (The typedef of another union
  /// being lowered names its declaration, or its one type where that does
  /// not refer to the union.)
  static bool _cyclic(DartType type, AliasDecl? own) => switch (type) {
    ListType(item: final inner) ||
    MapType(value: final inner) => _cyclic(inner, own),
    RefType(decl: final AliasDecl alias) =>
      alias.settled
          ? _cyclic(alias.target, own)
          : identical(alias, own) || _soFar[alias] == null,
    _ => false,
  };

  /// Whether [type] refers to [alias] but through a class or union: through
  /// lists, maps and the typedefs it names alone.
  static bool _reaches(DartType type, AliasDecl alias) => switch (type) {
    ListType(item: final inner) ||
    MapType(value: final inner) => _reaches(inner, alias),
    RefType(decl: final AliasDecl a) =>
      identical(a, alias) || a.settled && _reaches(a.target, alias),
    _ => false,
  };

  /// Whether every value of [b] is one of [a], as their types say: the
  /// same type (a typedef as the type it names), `num` of `int` and
  /// `double`, a primitive type of an enum's values of its kind, a union of
  /// a member's (a typedef made for a union being lowered of a member's
  /// lowered so far), a list of a list's items.
  static bool _admitsAll(DartType a, DartType b) {
    if (a == b) return true;
    if (b.nullable && !a.nullable) return false;
    final (x, y) = (_unaliased(a).nonNull, _unaliased(b).nonNull);
    if (x == y) return true;
    return switch ((x, y)) {
      (AnyType(), _) || (_, NeverType()) => true,
      (
        PrimType(prim: Prim.number),
        PrimType(prim: Prim.integer || Prim.float),
      ) =>
        true,
      (PrimType(:final prim), RefType(decl: EnumDecl(:final values))) =>
        values.every((v) => _ofPrim(prim, v.json)),
      (ListType(item: final p), ListType(item: final q)) => _admitsAll(p, q),
      (RefType(decl: final UnionDecl u), _) => u.variants.any(
        (v) => _admitsAll(v.type, y),
      ),
      (RefType(decl: final AliasDecl a), _) => (_soFar[a] ?? const []).any(
        (m) => _admitsAll(m.$2, y),
      ),
      _ => false,
    };
  }

  /// Whether [value] is of the Dart type [prim] says.
  static bool _ofPrim(Prim prim, Object? value) => switch (prim) {
    Prim.string => value is String,
    Prim.integer => value is int,
    Prim.number || Prim.float => value is num,
    Prim.boolean => value is bool,
  };

  /// Whether [type] admits only the empty list or the empty map.
  static bool _emptyOnly(DartType type) => switch (type) {
    ListType(item: NeverType(nullable: false)) => true,
    MapType(value: NeverType(nullable: false)) => true,
    _ => false,
  };

  /// oneOf admits a value only one member admits. A member that asks
  /// nothing but some keys ([Variant.keys]) does not admit exactly the
  /// objects without one of them. So among such members, of the same values
  /// ([MemberKeys.beside]), each lacks the key another requires where that
  /// is one key; where it is several, a Dart class cannot say that one of
  /// them is missing, and the member stays as it is. One that has all of
  /// another's keys admits nothing. A key left out of [view] is required on
  /// the other side only.
  List<Variant> _exclusive(List<Variant> variants, View view) {
    if (variants.where((v) => v.keys != null).length < 2) return variants;
    final keys = [
      for (final v in variants)
        v.keys == null
            ? null
            : [
                for (final k in v.keys!.names)
                  if (!_leftOut(v.info, k, view)) k,
              ],
    ];
    final out = <Variant>[];
    for (var i = 0; i < variants.length; i++) {
      final v = variants[i];
      final own = keys[i];
      if (own == null) {
        out.add(v);
        continue;
      }
      final missing = [
        for (var j = 0; j < variants.length; j++)
          if (j != i &&
              keys[j] != null &&
              variants[j].keys!.beside == v.keys!.beside)
            [
              for (final k in keys[j]!)
                if (!own.contains(k)) k,
            ],
      ];
      if (missing.any((m) => m.isEmpty)) continue;
      final forbidden = {
        for (final m in missing)
          if (m.length == 1) m.single,
      };
      // `type: object` alone says nothing of keys but what is not there.
      final object =
          v.info.object ??
          (v.info.effectiveKinds & Kind.object != 0 ? ObjectFacet() : null);
      if (forbidden.isEmpty || object == null) {
        out.add(v);
        continue;
      }
      // A named member narrowed is a class of the union's own.
      out.add(
        Variant(
          v.member,
          v.info.copyWith(
            object: object.forbidding(forbidden),
            clearAlias: true,
          ),
          keys: v.keys,
        ),
      );
    }
    return out;
  }

  /// Whether [view] leaves out property [key] of [info]'s objects.
  bool _leftOut(Info info, String key, View view) {
    final object = info.object;
    final property = object?.properties[key];
    if (property == null) return false;
    return _omits(object!, key, analyzer.propertyInfo(property), view);
  }

  /// Whether [view] leaves out the property [key] of [object], whose schema
  /// is [p]: a `readOnly` one what is sent, a `writeOnly` one what is
  /// received. In 3.1 and 3.2, where they are annotations, not one [object]
  /// requires, which every object has, whichever way it goes.
  bool _omits(ObjectFacet object, String key, Info p, View view) =>
      (view == View.write ? p.readOnly : p.writeOnly) &&
      !(_document.version.isJsonSchema && object.required.contains(key));

  /// Keys no object of [info], which has an object facet, has: those
  /// [ObjectFacet.forbidden] names, and the properties it does not require
  /// that admit no value.
  Set<String> _forbiddenKeys(Info info) {
    final object = info.object!;
    return {
      ...object.forbidden,
      for (final entry in object.properties.entries)
        if (!object.required.contains(entry.key) &&
            analyzer.propertyInfo(entry.value).isNever)
          entry.key,
    };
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

  static bool _primAdmitsAll(PrimType prim, Info literalsInfo) {
    final values = literalsInfo.literals!;
    return values.every((v) => v == null || _ofPrim(prim.prim, v));
  }

  /// A `oneOf` or `anyOf` member's location, with its position.
  static final _memberAt = RegExp(r'/(?:oneOf|anyOf)/([0-9]+)$');

  /// The word naming the variant of the member [v], the [index]th: its
  /// title, or the kinds it says, of which, where it lists values, those
  /// some value it lists is of (those oneOf leaves it): the kinds its
  /// `type` says, where one says them, else those of its values.
  String _variantHint(Variant v, int index) {
    final literals = v.info.literals;
    var kinds = v.info.effectiveKinds & ~Kind.nul;
    if (literals != null) {
      if (v.info.typed != Kind.all) kinds = v.info.typed & ~Kind.nul;
      final listed = literals.fold(0, (k, x) => k | Kind.of(x));
      for (final kind in const [
        Kind.object,
        Kind.array,
        Kind.string,
        Kind.number,
        Kind.boolean,
      ]) {
        if (listed & kind == 0) kinds &= ~kind;
      }
    }
    final title = v.info.doc.title;
    if (title != null && words(title).isNotEmpty) return pascalCase(title);
    return switch (kinds) {
      Kind.object => 'Object${index + 1}',
      Kind.array => 'List${index + 1}',
      Kind.string => 'String',
      Kind.integer => 'Int',
      Kind.number => 'Num',
      Kind.boolean => 'Bool',
      _ => 'Variant${index + 1}',
    };
  }

  /// Whether the type word [word] starts with the name [name], another word
  /// after it (`JsonList` with `Json`).
  static bool _namedAfter(String word, String name) {
    if (word.length <= name.length || !word.startsWith(name)) return false;
    final next = word[name.length];
    return next.toUpperCase() == next && next.toLowerCase() != next ||
        '0123456789'.contains(next);
  }

  /// A word naming [type] in a union's name (`String`, `IntList`), or
  /// `null` where it has none.
  static String? _typeWord(DartType type) => switch (type) {
    PrimType(:final prim) => switch (prim) {
      Prim.string => 'String',
      Prim.integer => 'Int',
      Prim.number => 'Num',
      Prim.float => 'Double',
      Prim.boolean => 'Bool',
    },
    RefType(:final decl) => decl.name,
    // A list or map of any value is the list or map.
    ListType(item: AnyType()) => 'List',
    MapType(value: AnyType()) => 'Map',
    ListType(:final item) => switch (_typeWord(item)) {
      final word? => '${word}List',
      null => null,
    },
    MapType(:final value) => switch (_typeWord(value)) {
      final word? => '${word}Map',
      null => null,
    },
    BytesType() => 'Bytes',
    _ => null,
  };

  /// What every value one of [shapes] decodes has, the shapes of the
  /// variants of a union that is a variant of another: its kinds, the keys
  /// each requires, the values each fixes alike, the keys none allows past
  /// those any does, and those each lacks. No values listed: members that
  /// only list values are one enum, not a union.
  static DecodeShape _commonShape(List<DecodeShape> shapes) {
    var kinds = 0;
    Set<String>? required;
    Map<String, Object?>? fixed;
    Set<String>? allowed = {};
    Set<String>? forbidden;
    for (final s in shapes) {
      kinds |= s.kinds;
      required = required == null
          ? {...s.required}
          : required.intersection(s.required);
      fixed = fixed == null
          ? {...s.fixed}
          : {
              for (final MapEntry(:key, :value) in fixed.entries)
                if (s.fixed.containsKey(key) && jsonEquals(s.fixed[key], value))
                  key: value,
            };
      final a = s.allowed;
      allowed = allowed == null || a == null ? null : {...allowed, ...a};
      forbidden = forbidden == null
          ? {...s.forbidden}
          : forbidden.intersection(s.forbidden);
    }
    return DecodeShape(
      kinds: kinds,
      required: required ?? const {},
      allowed: allowed,
      fixed: fixed ?? const {},
      forbidden: forbidden ?? const {},
    );
  }

  DecodeShape _shape(Info info, View view) {
    final kinds = info.effectiveKinds & ~Kind.nul;
    final object = info.object;
    final literals = info.literals;
    if (object == null || kinds & Kind.object == 0) {
      return DecodeShape(
        kinds: kinds,
        literals: literals == null ? null : [for (final v in literals) ?v],
      );
    }
    final keys = _keysInView(info, view).toSet();
    final fixed = <String, Object?>{};
    for (final key in keys) {
      final property = object.properties[key];
      if (property == null || !object.required.contains(key)) continue;
      final p = analyzer.propertyInfo(property);
      final values = p.literals;
      if (values != null && values.length == 1 && values.single != null) {
        fixed[key] = values.single;
      }
    }
    final lacking = _forbiddenKeys(info);
    return DecodeShape(
      kinds: kinds,
      required: object.required.intersection(keys),
      // A closed object is not closed to the keys it lacks.
      allowed: object.closed ? object.allowed!.difference(lacking) : null,
      fixed: fixed,
      // A closed object rejects them as an open one does.
      forbidden: lacking,
    );
  }

  /// The values of the property [d] names that select [v]: the keys of its
  /// `mapping` that name the member (an inline one by its URI) or the schema
  /// it refers to; and that schema's name under `components/schemas`, which
  /// 3.1 and 3.2 read unless `mapping` has that value, 3.0 where no key of
  /// `mapping` names it.
  List<String> _discriminatorValues(Discriminator? d, Variant v) {
    if (d == null) return const [];
    final target = v.info.alias ?? _aliasOf(v.member);
    final values = [
      for (final entry in d.mapping.entries)
        if (_namesMember(entry.value, v)) entry.key,
    ];
    if (target == null) return values;
    // `#/components/schemas/Cat` in the document is `Cat`.
    final tokens = target.pointer.split('/');
    if (target.file == _document.main &&
        tokens.length == 4 &&
        tokens[1] == 'components' &&
        tokens[2] == 'schemas') {
      final name = unescapeToken(tokens[3]);
      if (_document.version.isJsonSchema
          ? !d.mapping.containsKey(name)
          : values.isEmpty) {
        values.add(name);
      }
    }
    return values;
  }

  /// Whether [schema], which a discriminator names, is the member of [v] or
  /// the schema it refers to.
  bool _namesMember(Node? schema, Variant v) =>
      schema != null &&
      (schema.key == v.member.key ||
          schema.key == (v.info.alias ?? _aliasOf(v.member))?.key);

  /// The schema [member] refers to, where it is a `$ref` with keywords
  /// beside it (no alias then).
  Node? _aliasOf(Node member) {
    final ref = member.map?[r'$ref'];
    if (ref is! String) return null;
    return _document.resolve(member, ref);
  }

  /// [variants] with each before those it is within, else in document
  /// order.
  static List<VariantDecl> _bySpecificity(List<VariantDecl> variants) {
    final out = <VariantDecl>[];
    final left = [...variants];
    while (left.isNotEmpty) {
      // The first one no other remaining one is strictly within: there is
      // one, as being within is reflexive and transitive.
      final next = left.firstWhere(
        (v) => !left.any(
          (w) =>
              !identical(w, v) &&
              w.shape.within(v.shape) &&
              !v.shape.within(w.shape),
        ),
      );
      out.add(next);
      left.remove(next);
    }
    return out;
  }

  void _warnAlike(UnionDecl decl, List<VariantDecl> variants) {
    for (var i = 0; i < variants.length; i++) {
      for (var j = 0; j < i; j++) {
        final a = variants[j];
        final b = variants[i];
        // The discriminator tells them apart: each has values of it, or
        // one has and the other takes the values it does not list.
        bool named(VariantDecl v) =>
            v.discriminatorValues.isNotEmpty || v.discriminatorDefault;
        if (named(a) && named(b)) continue;
        if (a.shape.within(b.shape) &&
            b.shape.within(a.shape) &&
            a.shape.kinds & Kind.object != 0 &&
            a.shape.literals == null) {
          _diagnostics.warn(
            b.at,
            'decoded as ${b.name} only where ${a.at} does not decode: the '
            'keys and values Dart checks do not tell them apart',
          );
        }
      }
    }
  }
}
