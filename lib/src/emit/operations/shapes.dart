/// The shapes a multipart or form response's values are read by (see the
/// runtime's `igataPartFields`): how each value is read from its text, by
/// what its type holds.
library;

import '../../ir/nominal_ir.dart';
import '../code_writer.dart';
import '../codec.dart';
import 'types.dart';

/// How a value is read: one value by what it may be (a string, another
/// JSON value, binary content), an object by its fields, an array by its
/// items, or a class's object by a function that gives its shape.
sealed class Shape {
  /// The shape of a value of [type]; the shape of a class nested in it is
  /// a function [codec] writes, so that a class may reach itself.
  factory of(DartType type, Codec codec) => _of(type, codec, nested: false);

  /// The Dart expression of it, a constant.
  String get code;
}

/// One value, by what it may be.
final class const _Kind(final bool string, final bool other, final bool bytes)
    implements Shape {
  @override
  String get code {
    final kinds = [string, other, bytes].where((k) => k).length;
    return kinds > 1
        ? "'any'"
        : bytes
        ? "'bytes'"
        : string
        ? "'text'"
        : "'json'";
  }
}

/// An object: its fields' shapes, and other keys'.
final class ObjectShape(final Map<String, Shape> fields, final Shape other)
    implements Shape {
  @override
  String get code =>
      '(fields: <String, Object?>{${[for (final MapEntry(:key, :value) in fields.entries) '${dartString(key)}: ${value.code}'].join(', ')}}, '
      'other: ${other.code})';
}

/// An array: its items' shapes by position, and past them.
final class ArrayShape(final List<Shape> prefix, final Shape rest)
    implements Shape {
  @override
  String get code =>
      '(prefix: <Object?>[${prefix.map((s) => s.code).join(', ')}], rest: ${rest.code})';
}

/// The objects of [decls], a class's or another's whose values are objects,
/// or what any of several reads, by the function [codec] writes for them.
final class _Objects(final List<Decl> decls, final Codec codec)
    implements Shape {
  /// The shape the function returns.
  Shape get expanded => decls
      .expand((d) => _members(RefType(d)))
      .map((type) => _one(type, codec))
      .reduce((a, b) => _merge(a, b, codec));

  @override
  String get code {
    final name = '_shape_${decls.map((d) => d.name).join('_')}';
    if (!codec.functions.containsKey(name)) {
      // Taken before it is written, for one that reaches itself.
      codec.functions[name] = '';
      codec.functions[name] = 'Object? $name() => const ${expanded.code};';
    }
    return name;
  }
}

const _any = _Kind(true, true, true);
const _json = _Kind(false, true, false);

/// The types of the values of [type]: those of its members, where it is a
/// union.
Iterable<DartType> _members(DartType type) => switch (resolved(type)) {
  RefType(decl: UnionDecl(:final variants)) => variants.expand(
    (v) => _members(v.type),
  ),
  final type => [type],
};

bool _isObject(DartType type) =>
    type is MapType || type is RefType && type.decl is ClassDecl;

bool _isArray(DartType type) =>
    type is ListType || type is RefType && type.decl is TupleDecl;

/// The shape of [type], a multipart body or what is [nested] in one: an
/// object or array where every value of it is one (`null` has no part), else
/// one value. A class, or another declaration that may reach itself, nested
/// in one is its function.
Shape _of(DartType type, Codec codec, {required bool nested}) {
  final members = _members(type);
  if (!members.every(_isObject) && !members.every(_isArray)) {
    return _whole(type);
  }
  if (nested && members.every(_isObject)) {
    final classes = [
      for (final m in members)
        if (m case RefType(:final decl)) decl,
    ];
    if (classes.length == members.length) return _Objects(classes, codec);
    if (type.throughAliases case RefType(:final decl)) {
      return _Objects([decl], codec);
    }
  }
  return members
      .map((type) => _one(type, codec))
      .reduce((a, b) => _merge(a, b, codec));
}

/// The shape of [type], one type of objects or arrays: an array's items are
/// each read whole.
Shape _one(DartType type, Codec codec) => switch (type) {
  ListType(:final item) => ArrayShape(const [], _whole(item)),
  RefType(decl: TupleDecl(:final items)) => ArrayShape(
    items.map(_whole).toList(),
    _any,
  ),
  MapType(:final value) => ObjectShape(
    const {},
    _of(value, codec, nested: true),
  ),
  _ => _object((type as RefType).decl as ClassDecl, codec),
};

/// The shape of [decl]'s objects.
ObjectShape _object(ClassDecl decl, Codec codec) => ObjectShape(
  {for (final f in decl.fields) f.json: _of(f.type, codec, nested: true)},
  switch (decl.additional) {
    null => _any,
    final additional => _of(additional, codec, nested: true),
  },
);

/// How a value of [type] is read as one: a string that may be `null` as
/// another value too.
_Kind _whole(DartType type) {
  final kinds = [
    for (final member in _members(type))
      switch (member) {
        AnyType() => _any,
        PrimType(prim: Prim.string) => const _Kind(true, false, false),
        BytesType() => const _Kind(false, false, true),
        RefType(decl: EnumDecl(:final valueType)) => _Kind(
          valueType == 'String' || valueType == 'Object',
          valueType != 'String',
          false,
        ),
        _ => _json,
      },
  ].reduce(_either);
  return kinds.string && type.throughAliases.nullable
      ? _either(kinds, _json)
      : kinds;
}

/// What a value of [a] or [b] may be.
_Kind _either(_Kind a, _Kind b) =>
    _Kind(a.string || b.string, a.other || b.other, a.bytes || b.bytes);

/// What reads a value of [a] or [b]: an object's fields as either reads
/// them (where one names it, its own), an array's items as either, else
/// one value that may be either.
Shape _merge(Shape a, Shape b, Codec codec) => switch ((a, b)) {
  (_Objects(decls: final x), _Objects(decls: final y)) => _Objects(
    {...x, ...y}.toList(),
    codec,
  ),
  (final _Objects x, final ObjectShape y) => _merge(x.expanded, y, codec),
  (final ObjectShape x, final _Objects y) => _merge(x, y.expanded, codec),
  (final ObjectShape x, final ObjectShape y) => ObjectShape({
    for (final key in {...x.fields.keys, ...y.fields.keys})
      key: switch ((x.fields[key], y.fields[key])) {
        (final s?, final t?) => _merge(s, t, codec),
        (final s, final t) => (s ?? t)!,
      },
  }, _merge(x.other, y.other, codec)),
  (final ArrayShape x, final ArrayShape y) => ArrayShape([
    for (var i = 0; i < x.prefix.length || i < y.prefix.length; i++)
      _merge(
        i < x.prefix.length ? x.prefix[i] : x.rest,
        i < y.prefix.length ? y.prefix[i] : y.rest,
        codec,
      ),
  ], _merge(x.rest, y.rest, codec)),
  _ => _either(_holds(a), _holds(b)),
};

/// What a value of [shape] may be: an object or array is another value.
_Kind _holds(Shape shape) => switch (shape) {
  final _Kind kind => kind,
  _ => _json,
};
