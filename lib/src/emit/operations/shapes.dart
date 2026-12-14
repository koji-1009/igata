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

/// The objects of [decls], a class's or what any of several reads, by the
/// function [codec] writes for them.
final class _Classes(final List<ClassDecl> decls, final Codec codec)
    implements Shape {
  /// The shape the function returns.
  Shape get expanded => decls
      .map<Shape>((d) => _object(d, codec))
      .reduce((a, b) => _merge(a, b, codec));

  @override
  String get code {
    final name = '_shape_${decls.map((d) => d.name).join('_')}';
    if (!codec.functions.containsKey(name)) {
      // Taken before it is written, for a class that reaches itself.
      codec.functions[name] = '';
      codec.functions[name] = 'Object? $name() => const ${expanded.code};';
    }
    return name;
  }
}

const _any = _Kind(true, true, true);
const _json = _Kind(false, true, false);

/// The shape of [type]; a class [nested] in another by its function.
Shape _of(DartType type, Codec codec, {required bool nested}) {
  final shape = switch (resolved(type)) {
    AnyType() => _any,
    PrimType(prim: Prim.string) => const _Kind(true, false, false),
    BytesType() => const _Kind(false, false, true),
    RefType(decl: EnumDecl(:final valueType)) => _Kind(
      valueType == 'String' || valueType == 'Object',
      valueType != 'String',
      false,
    ),
    ListType(:final item) => ArrayShape(
      const [],
      _of(item, codec, nested: true),
    ),
    RefType(decl: TupleDecl(:final items)) => ArrayShape([
      for (final item in items) _of(item, codec, nested: true),
    ], _any),
    MapType(:final value) => ObjectShape(
      const {},
      _of(value, codec, nested: true),
    ),
    RefType(decl: final ClassDecl decl) =>
      nested ? _Classes([decl], codec) : _object(decl, codec),
    RefType(decl: UnionDecl(:final variants)) => [
      for (final v in variants) _of(v.type, codec, nested: nested),
    ].reduce((a, b) => _merge(a, b, codec)),
    _ => _json,
  };
  return type.throughAliases.nullable ? _merge(shape, _json, codec) : shape;
}

/// The shape of [decl]'s objects.
ObjectShape _object(ClassDecl decl, Codec codec) => ObjectShape(
  {for (final f in decl.fields) f.json: _of(f.type, codec, nested: true)},
  switch (decl.additional) {
    null => _any,
    final additional => _of(additional, codec, nested: true),
  },
);

/// What reads a value of [a] or [b]: an object's fields as either reads
/// them (where one names it, its own), an array's items as either, else
/// one value that may be either.
Shape _merge(Shape a, Shape b, Codec codec) => switch ((a, b)) {
  (_Classes(decls: final x), _Classes(decls: final y)) => _Classes(
    {...x, ...y}.toList(),
    codec,
  ),
  (final _Classes c, _) => _merge(c.expanded, b, codec),
  (_, final _Classes c) => _merge(a, c.expanded, codec),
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
  _ => _Kind(
    _holds(a).string || _holds(b).string,
    _holds(a).other || _holds(b).other,
    _holds(a).bytes || _holds(b).bytes,
  ),
};

/// What a value of [shape] may be: an object or array is another value.
_Kind _holds(Shape shape) => switch (shape) {
  final _Kind kind => kind,
  _ => _json,
};
