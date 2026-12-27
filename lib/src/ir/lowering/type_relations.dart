/// How Dart types relate: one type as another, one admitting every value of
/// another, a typedef that refers to itself, the declarations types reach,
/// and a type made nullable or not.
library;

import '../nominal_ir.dart';
import '../semantics_ir.dart';

/// The declarations of [decls] that [roots] and the types [used] reach, in
/// the order of [decls], but the typedefs that are not declared
/// ([AliasDecl.inlined]). A union no type reaches is none that its variants
/// implement.
List<Decl> declsReached(
  Iterable<Decl> roots,
  Iterable<DartType> used,
  List<Decl> decls,
) {
  final reached = Set<Decl>.identity()..addAll(_reached(roots, used));
  for (final d in reached) {
    unionsOf(d)?.retainWhere(reached.contains);
  }
  return [
    for (final d in decls)
      if (reached.contains(d) && !(d is AliasDecl && d.inlined)) d,
  ];
}

/// The unions [decl] is a variant of, where it can be one itself.
List<UnionDecl>? unionsOf(Decl? decl) => switch (decl) {
  ClassDecl(:final unions) ||
  TupleDecl(:final unions) ||
  EnumDecl(:final unions) ||
  UnionDecl(:final unions) => unions,
  AliasDecl() || HolderDecl() || null => null,
};

/// Whether a value of [type] may hold one of [union], or be one.
bool holds(DartType type, UnionDecl union) =>
    _reached(const [], [type]).contains(union);

/// Whether what [decl] holds is not all known yet: a value of it may hold
/// one of a class or tuple whose fields or items are being lowered
/// ([Decl.open]), or of a schema whose typedef is not settled.
bool holdsOpen(Decl decl) =>
    _reached([decl], const []).any((d) => d is AliasDecl ? !d.settled : d.open);

/// The typedefs of lists and maps that the values of [types] are of or hold
/// and that [around] says are of the schemas a union is inside. (One of a
/// declaration names that, whatever it holds.) [listed] gives a list or map
/// whose type is not known yet as one.
Set<AliasDecl> aliasesAround(
  Iterable<DartType> types,
  DartType Function(DartType type) listed,
  bool Function(AliasDecl alias) around,
) => {
  for (final d in _reached(const [], types))
    if (d is AliasDecl &&
        d.settled &&
        !d.inlined &&
        listed(d.target) is! RefType &&
        around(d))
      d,
};

/// The declarations [roots] and the types [used] reach, as they are found:
/// what their values hold.
Iterable<Decl> _reached(Iterable<Decl> roots, Iterable<DartType> used) sync* {
  final seen = Set<Decl>.identity();
  final queue = [...roots];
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
    yield decl;
    switch (decl) {
      case ClassDecl():
        for (final f in decl.fields) {
          visit(f.type);
        }
        if (decl.additional case final additional?) visit(additional);
      case UnionDecl():
        for (final v in decl.variants) {
          visit(v.type);
        }
      case AliasDecl():
        if (decl.settled) visit(decl.target);
      case HolderDecl():
        visit(decl.value);
      case TupleDecl():
        decl.items.forEach(visit);
      case EnumDecl():
        break;
    }
  }
}

/// [type], nullable as [nullable] says.
DartType nullableAs(DartType type, bool nullable) =>
    nullable ? type.asNullable : type.nonNull;

/// The type of the one value [value] a property has.
DartType constantType(Object? value) => switch (value) {
  String() => const PrimType(Prim.string),
  int() => const PrimType(Prim.integer),
  double() => const PrimType(Prim.number),
  bool() => const PrimType(Prim.boolean),
  _ => const AnyType(nullable: false),
};

/// Whether [a] and [b] are one Dart type: a typedef as the type it names, a
/// class that holds a list or map in place of one ([HolderDecl]) as that,
/// declarations alike member for member and variant for variant (their
/// names aside). [assumed] holds the declarations taken to be alike while
/// they are compared: compared again inside themselves, they are. Those of
/// [apart] are types of their own.
bool sameType(
  DartType a,
  DartType b,
  Set<(Decl, Decl)> assumed, [
  Set<AliasDecl> apart = const {},
]) {
  final x = unaliased(a, apart);
  final y = unaliased(b, apart);
  if (x.nullable != y.nullable) return false;
  return switch ((x, y)) {
    (RefType(decl: HolderDecl(:final value)), final other) ||
    (final other, RefType(decl: HolderDecl(:final value)))
        when other is ListType || other is MapType =>
      sameType(value, other.nonNull, assumed, apart),
    (AnyType(), AnyType()) ||
    (NeverType(), NeverType()) ||
    (BytesType(), BytesType()) => true,
    (PrimType(prim: final p), PrimType(prim: final q)) => p == q,
    (ListType(item: final p), ListType(item: final q)) ||
    (
      MapType(value: final p),
      MapType(value: final q),
    ) => sameType(p, q, assumed, apart),
    (RefType(decl: final p), RefType(decl: final q)) => sameDecl(
      p,
      q,
      assumed,
      apart,
    ),
    _ => false,
  };
}

bool _sameTypes(
  List<DartType> a,
  List<DartType> b,
  Set<(Decl, Decl)> assumed,
  Set<AliasDecl> apart,
) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!sameType(a[i], b[i], assumed, apart)) return false;
  }
  return true;
}

/// [type], a typedef as the type it names, where that is known, but one of
/// [apart].
DartType unaliased(DartType type, [Set<AliasDecl> apart = const {}]) {
  var t = type;
  while (true) {
    if (t case RefType(decl: final AliasDecl alias, :final nullable)
        when alias.settled && !apart.contains(alias)) {
      t = nullable ? alias.target.asNullable : alias.target.nonNull;
    } else {
      return t;
    }
  }
}

/// [type], each typedef as the type it names, where that is known, but those
/// of [apart]: also those of a list's or stream's items and a map's values.
/// The headers of a stream's items, fields of a record, are in the order of
/// their names, as theirs does not tell records apart.
DartType spelledOut(DartType type, [Set<AliasDecl> apart = const {}]) =>
    switch (unaliased(type, apart)) {
      ListType(:final item, :final nullable) => ListType(
        spelledOut(item, apart),
        nullable: nullable,
      ),
      MapType(:final value, :final nullable) => MapType(
        spelledOut(value, apart),
        nullable: nullable,
      ),
      StreamType(item: final item?, :final nullable, :final headers) =>
        StreamType(
          spelledOut(item, apart),
          nullable: nullable,
          headers: [
            for (final (name, type) in headers) (name, spelledOut(type, apart)),
          ]..sort((a, b) => a.$1.compareTo(b.$1)),
        ),
      final other => other,
    };

/// Whether [a] and [b] are alike, as [sameType] says: no two are while one
/// is [Decl.open].
bool sameDecl(
  Decl a,
  Decl b,
  Set<(Decl, Decl)> assumed, [
  Set<AliasDecl> apart = const {},
]) {
  if (identical(a, b)) return true;
  if (a.open || b.open) return false;
  if (!assumed.add((a, b))) return true;
  switch ((a, b)) {
    case (final ClassDecl p, final ClassDecl q):
      if (p.fields.length != q.fields.length || !_sameShape(p.shape, q.shape)) {
        return false;
      }
      final (x, y) = (p.additional, q.additional);
      if (x == null || y == null ? x != y : !sameType(x, y, assumed, apart)) {
        return false;
      }
      // In whatever order they are.
      final others = {for (final g in q.fields) g.json: g};
      for (final f in p.fields) {
        final g = others[f.json];
        if (g == null ||
            f.name != g.name ||
            f.presence != g.presence ||
            f.hasConstant != g.hasConstant ||
            !jsonEquals(f.constant, g.constant) ||
            !sameType(f.type, g.type, assumed, apart)) {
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
      final (ps, qs) = (_byKinds(p), _byKinds(q));
      if (p.discriminator != q.discriminator || ps.length != qs.length) {
        return false;
      }
      for (var i = 0; i < ps.length; i++) {
        final (v, vOne) = ps[i];
        final (w, wOne) = qs[i];
        if (vOne != wOne ||
            v.direct != w.direct ||
            !_sameShape(v.shape, w.shape) ||
            !jsonEquals(v.discriminatorValues, w.discriminatorValues) ||
            v.discriminatorDefault != w.discriminatorDefault ||
            !sameType(v.type, w.type, assumed, apart)) {
          return false;
        }
      }
      return true;
    case (final TupleDecl p, final TupleDecl q):
      return _sameTypes(p.items, q.items, assumed, apart);
    default:
      return false;
  }
}

/// The variants of [union] in the order of the kinds of values that tell them
/// apart, those of a union that is one of them as its own. Those with kinds
/// in common stay in their order, each with those kinds, and with whether one
/// alone may admit a value, which is so of one apart from the others.
List<(VariantDecl, bool)> _byKinds(UnionDecl union) => [
  for (final (_, variants, one) in _ofKinds(union)..sort((a, b) => a.$1 - b.$1))
    for (final v in variants) (v, one),
];

/// The variants of [union] by the kinds of values that tell them apart
/// ([_byKinds]).
List<(int, List<VariantDecl>, bool)> _ofKinds(UnionDecl union) {
  final variants = union.variants;
  final apart = <int>[];
  for (final v in variants) {
    var kinds = v.shape.kinds;
    apart.removeWhere((k) {
      if (k & kinds == 0) return false;
      kinds |= k;
      return true;
    });
    apart.add(kinds);
  }
  final all = <(int, List<VariantDecl>, bool)>[];
  for (final kinds in apart) {
    final alike = [
      for (final v in variants)
        if (v.shape.kinds & ~kinds == 0) v,
    ];
    if (alike
        case [
          VariantDecl(direct: true, type: RefType(decl: final UnionDecl inner)),
        ]
        when inner.discriminator == null) {
      all.addAll(_ofKinds(inner));
    } else {
      all.add((kinds, alike, alike.length == 1 || union.exactlyOne));
    }
  }
  return all;
}

/// Whether classes [a] and [b], two, are the same but for their names: the
/// same fields of the same types ([named] gives typedefs as the types they
/// name, also those that are types of their own as a member), other values,
/// and keys decoding checks. Neither is [Decl.open].
bool sameClass(
  ClassDecl a,
  ClassDecl b,
  DartType Function(DartType type) named,
) {
  bool same(DartType x, DartType y) => named(x) == named(y);
  final (x, y) = (a.additional, b.additional);
  if (a.fields.length != b.fields.length ||
      (x == null || y == null ? x != y : !same(x, y))) {
    return false;
  }
  for (var i = 0; i < a.fields.length; i++) {
    final f = a.fields[i];
    final g = b.fields[i];
    if (f.json != g.json ||
        f.name != g.name ||
        !same(f.type, g.type) ||
        f.presence != g.presence ||
        f.hasConstant != g.hasConstant ||
        !jsonEquals(f.constant, g.constant)) {
      return false;
    }
  }
  return _sameShape(a.shape, b.shape);
}

/// Whether decoding checks the same of a value by [s] and by [t].
bool _sameShape(DecodeShape s, DecodeShape t) {
  return s.kinds == t.kinds &&
      sameKeys(s.required, t.required) &&
      sameKeys(s.allowed, t.allowed) &&
      sameKeys(s.forbidden, t.forbidden) &&
      jsonEquals(s.fixed, t.fixed) &&
      (s.literals == null
          ? t.literals == null
          : t.literals != null && jsonEquals(s.literals, t.literals));
}

/// Whether the type [a] admits every value of [b], another: `num` every
/// `int` and `double`, a list of any items every list and tuple, and the
/// empty list is a list of any items; so for maps, and a map of any values
/// every object a class is.
bool subsumes(DartType a, DartType b) => switch ((a, b)) {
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
/// are so in [b] ([DecodeShape.within]), [a] keeps each key [b] does
/// ([keepsKeys]), and each key [b] admits has a value [a] admits there
/// ([admitsAll]). Neither is [Decl.open].
bool classAdmitsAll(ClassDecl a, ClassDecl b) {
  if (!b.shape.within(a.shape) || !keepsKeys(a, b)) return false;
  final bAllowed = b.shape.allowed;
  // The values of the keys [b] has no field for, where it admits them.
  final bOthers = bAllowed == null ? b.additional ?? const AnyType() : null;
  for (final f in a.fields) {
    final g = b.fields.where((g) => g.json == f.json).firstOrNull;
    if (g != null) {
      if (!admitsAll(f.type, g.type)) return false;
    } else if (!b.shape.forbidden.contains(f.json) &&
        (bAllowed == null || bAllowed.contains(f.json)) &&
        (bOthers == null || !admitsAll(f.type, bOthers))) {
      return false;
    }
  }
  return bOthers == null || admitsAll(a.additional ?? const AnyType(), bOthers);
}

/// Whether the tuple [a] holds every value of the tuple [b], item for item.
/// Neither is [Decl.open].
bool tupleAdmitsAll(TupleDecl a, TupleDecl b) =>
    a.items.length == b.items.length &&
    a.items.indexed.every((i) => admitsAll(i.$2, b.items[i.$1]));

/// Whether [a] keeps every key of an object that [b] does: it has a field for
/// each of [b]'s, and the other keys where [b] has them. Neither is
/// [Decl.open].
bool keepsKeys(ClassDecl a, ClassDecl b) =>
    (b.additional == null || a.additional != null) &&
    a.keys.length >= b.keys.length &&
    a.keys.containsAll(b.keys);

/// Has [a], the class made for a union's member, and its fields note only
/// the constraints that the values of [b], the class of a member left out,
/// meet too, where [a] holds those. So do the classes made for the items of a
/// tuple's: those [own] says are the member's. Of a key [b] has no field for,
/// [at] is what the member says. [admits] tells whether a class holds every
/// value of another, and [alike] gives a tuple's with all it holds, where it is
/// another's item for item.
void noteBoth(
  Decl a,
  Decl b,
  bool Function(Decl decl) own,
  Doc Function(String key) at,
  bool Function(ClassDecl a, ClassDecl b) admits,
  TupleDecl? Function(TupleDecl a, TupleDecl b) alike,
) {
  if (a is TupleDecl && b is TupleDecl) {
    if (alike(a, b) case final whole?) {
      _noteAlike(a, whole, own, {});
    } else if (tupleAdmitsAll(a, b)) {
      a.doc = a.doc.either(b.doc);
    }
  } else if (a is ClassDecl && b is ClassDecl && admits(a, b)) {
    a.doc = a.doc.either(b.doc);
    for (final f in a.fields) {
      final g = b.fields.where((g) => g.json == f.json).firstOrNull;
      // No value of [b] has the key.
      if (g == null && b.shape.excludes(f.json)) continue;
      f.doc = f.doc.either(g?.doc ?? at(f.json));
    }
  }
}

/// [noteBoth] of [a] and [b], alike ([sameDecl]), and of what is declared
/// inside them. [noted] holds those it was called with before.
void _noteAlike(
  Decl a,
  Decl b,
  bool Function(Decl decl) own,
  Set<(Decl, Decl)> noted,
) {
  if (!own(a) || !noted.add((a, b))) return;
  a.doc = a.doc.either(b.doc);
  if (a is ClassDecl && b is ClassDecl) {
    final others = _byKey(b);
    for (final (i, f) in _byKey(a).indexed) {
      f.doc = f.doc.either(others[i].doc);
    }
  }
  void types(DartType a, DartType b) {
    switch ((unaliased(a), unaliased(b))) {
      case (ListType(item: final p), ListType(item: final q)) ||
          (MapType(value: final p), MapType(value: final q)):
        types(p, q);
      case (RefType(decl: final p), RefType(decl: final q)):
        _noteAlike(p, q, own, noted);
      case _:
    }
  }

  final others = _typesIn(b);
  for (final (i, type) in _typesIn(a).indexed) {
    types(type, others[i]);
  }
}

/// The fields of [decl] in the order of their keys: [sameDecl] compares them
/// in whatever order they are.
List<Field> _byKey(ClassDecl decl) =>
    [...decl.fields]..sort((f, g) => f.json.compareTo(g.json));

/// The types of the values [decl] holds, in an order that is the same of two
/// alike ([sameDecl]).
List<DartType> _typesIn(Decl decl) => switch (decl) {
  ClassDecl() => [for (final f in _byKey(decl)) f.type, ?decl.additional],
  UnionDecl() => [for (final (v, _) in _byKinds(decl)) v.type],
  TupleDecl() => decl.items,
  _ => const [],
};

/// Whether every object of the type [b], of a member of a union, is one of
/// [a], another's: the same type, a map of any values, or a class that
/// [admits] every object of a class.
bool holdsObjects(
  DartType a,
  DartType b,
  bool Function(ClassDecl a, ClassDecl b) admits,
) =>
    a == b ||
    subsumes(a, b) ||
    switch ((a, b)) {
      (RefType(decl: final ClassDecl p), RefType(decl: final ClassDecl q)) =>
        admits(p, q),
      _ => false,
    };

/// The members a union lowered has, with their types, by the typedef
/// made for what refers to it inside it: it admits what they admit.
final Expando<List<(Variant, DartType)>> loweredSoFar = Expando();

/// Whether [type], as the type of the typedef [own] (made for a union
/// being lowered, if one is), makes a typedef refer to itself: it refers,
/// but through a declaration, to [own] or to the typedef of a schema being
/// lowered, whose type is not known yet, where no class or union is in
/// between ([direct]). (The typedef of another union being lowered names its
/// declaration, or its one type where that does not refer to the union.)
bool cyclic(
  DartType type,
  AliasDecl? own,
  bool Function(AliasDecl alias) direct,
) => switch (type) {
  ListType(item: final inner) ||
  MapType(value: final inner) => cyclic(inner, own, direct),
  RefType(decl: final AliasDecl alias) =>
    alias.settled
        ? cyclic(alias.target, own, direct)
        : identical(alias, own) || loweredSoFar[alias] == null && direct(alias),
  _ => false,
};

/// Whether every value of [b] is one of [a], as their types say: the
/// same type (a typedef as the type it names), `num` of `int` and
/// `double`, a primitive type of an enum's values of its kind, a union of
/// a member's (a typedef made for a union being lowered of a member's
/// lowered so far: [loweredSoFar]), a list of a list's items. The typedefs
/// of [apart] are types of their own.
bool admitsAll(DartType a, DartType b, [Set<AliasDecl> apart = const {}]) {
  if (a == b) return true;
  if (b.nullable && !a.nullable) return false;
  final (x, y) = (spelledOut(a, apart).nonNull, spelledOut(b, apart).nonNull);
  if (x == y) return true;
  return switch ((x, y)) {
    (AnyType(), _) || (_, NeverType()) => true,
    (PrimType(prim: Prim.number), PrimType(prim: Prim.integer || Prim.float)) =>
      true,
    (PrimType(:final prim), RefType(decl: EnumDecl(:final values))) =>
      values.every((v) => _ofPrim(prim, v.json)),
    (ListType(item: final p), ListType(item: final q)) => admitsAll(
      p,
      q,
      apart,
    ),
    (RefType(decl: final UnionDecl u), _) => u.variants.any(
      (v) => admitsAll(v.type, y, apart),
    ),
    (RefType(decl: final AliasDecl a), _) => (loweredSoFar[a] ?? const []).any(
      (m) => admitsAll(m.$2, y, apart),
    ),
    _ => false,
  };
}

/// Whether the primitive type [prim] admits every value [literalsInfo]
/// lists.
bool primAdmitsAll(PrimType prim, Info literalsInfo) {
  final values = literalsInfo.literals!;
  return values.every((v) => v == null || _ofPrim(prim.prim, v));
}

/// Whether [value] is of the Dart type [prim] says.
bool _ofPrim(Prim prim, Object? value) => switch (prim) {
  Prim.string => value is String,
  Prim.integer => value is int,
  Prim.number || Prim.float => value is num,
  Prim.boolean => value is bool,
};

/// Whether [type] admits only the empty list or the empty map.
bool _emptyOnly(DartType type) => switch (type) {
  ListType(item: NeverType(nullable: false)) => true,
  MapType(value: NeverType(nullable: false)) => true,
  _ => false,
};
