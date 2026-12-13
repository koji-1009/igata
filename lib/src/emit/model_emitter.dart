/// The models as Dart: classes, enums, sealed unions and typedefs, with
/// their own JSON codec. Under freezed the classes are freezed's, which
/// gives them `==`, `hashCode`, `copyWith` and `toString`; under equatable
/// they mix in `Equatable`, which gives `==`, `hashCode` and `toString` by
/// their `props`; the rest is the same.
library;

import '../ir/nominal_ir.dart';
import '../ir/semantics_ir.dart';
import '../options.dart';
import 'code_writer.dart';
import 'codec.dart';

/// The models library's source, [fileName] in the output directory, where
/// [clientImport] is the runtime's URI.
String emitModels(
  List<Decl> decls, {
  required List<String> header,
  required String fileName,
  required String clientImport,
  Serializer serializer = Serializer.plain,
}) {
  final codec = Codec(inModels: true)
    ..use('_deepEquals')
    ..use('_deepHash');
  final body = CodeWriter();
  _omittable(body);
  for (final decl in decls) {
    body.line();
    switch (decl) {
      case ClassDecl():
        _class(body, codec, decl, serializer);
      case EnumDecl():
        _enum(body, codec, decl);
      case UnionDecl():
        _union(body, codec, decl, serializer);
      case AliasDecl():
        body
          ..doc(decl.doc)
          ..line('typedef ${decl.name} = ${codec.typeName(decl.target)};');
      case HolderDecl():
        _holder(body, codec, decl, serializer);
      case TupleDecl():
        _tuple(body, codec, decl, serializer);
    }
  }
  codec.writeHelpers(body);
  final out = CodeWriter();
  header.forEach(out.line);
  final stem = fileName.substring(0, fileName.length - '.dart'.length);
  // The serializer's code is for the classes only: none without one.
  final classes = decls.any(
    (d) => switch (d) {
      ClassDecl() || HolderDecl() || TupleDecl() => true,
      UnionDecl(:final variants) => variants.any((v) => !v.direct),
      _ => false,
    },
  );
  // Each import by its URI, `package:` ones before relative ones.
  final imports = [
    if (serializer == Serializer.equatable && classes)
      ('package:equatable/equatable.dart', ''),
    if (codec.usesBinaryContent) (clientImport, ' show BinaryContent'),
  ];
  int rank(String uri) => uri.startsWith('package:') ? 0 : 1;
  imports.sort(
    (a, b) => rank(a.$1) != rank(b.$1)
        ? rank(a.$1) - rank(b.$1)
        : a.$1.compareTo(b.$1),
  );
  if (imports.isNotEmpty) out.line();
  for (final (uri, show) in imports) {
    out.line('import ${dartString(uri)}$show;');
  }
  if (serializer == Serializer.freezed && classes) {
    out
      ..line()
      ..line("import 'package:freezed_annotation/freezed_annotation.dart';")
      ..line()
      ..line("part '$stem.freezed.dart';");
  }
  return (out..append(body)).toString();
}

/// Whether [type] is `Never`, as written or through a typedef.
bool _isNever(DartType type) => switch (_named(type)) {
  NeverType(nullable: false) => true,
  _ => false,
};

/// The type a typedef [type] names, or [type].
DartType _named(DartType type) => switch (type) {
  RefType(decl: AliasDecl(:final target), :final nullable) => _named(
    nullable ? target.asNullable : target,
  ),
  _ => type,
};

/// The annotation of a freezed class: freezed writes no JSON.
const _freezed = '@Freezed(fromJson: false, toJson: false)';

/// The names a freezed models library imports that a field takes: those of
/// `dart:core` and of freezed_annotation 3.1.0, which exports meta 1.19.0
/// and json_annotation 4.12.0, but type names, names that start with `$`,
/// and names no field takes. freezed's mixin declares the fields, so in the
/// class such a name is the import's, and the field is `this.name`.
const _freezedImported = {
  'deprecated', 'identityHashCode', 'print', 'unfreezed', //
  'alwaysThrows', 'awaitNotRequired', 'checked', 'doNotStore', 'doNotSubmit',
  'experimental', 'factory', 'immutable', 'internal', 'isTest', 'isTestGroup',
  'literal', 'mustBeConst', 'mustBeOverridden', 'mustCallSuper', 'nonVirtual',
  'optionalTypeArgs', 'protected', 'redeclare', 'reopen', 'required', 'sealed',
  'virtual', 'visibleForOverriding', 'visibleForTesting',
};

void _omittable(CodeWriter w) {
  w
    ..line()
    ..line('/// A property that may be left out: [Omitted], or [Present] with')
    ..line('/// its value, which may be `null`.')
    ..block('sealed class Omittable<T> {', () {
      w.line('const Omittable();');
    })
    ..line()
    ..line('/// A property left out.')
    ..block('final class Omitted<T> extends Omittable<T> {', () {
      w
        ..line('/// The property left out.')
        ..line('const Omitted();')
        ..line()
        ..line('@override')
        ..line('bool operator ==(Object other) => other is Omitted;')
        ..line()
        ..line('@override')
        ..line('int get hashCode => 0;')
        ..line()
        ..line('@override')
        ..line("String toString() => 'Omitted()';");
    })
    ..line()
    ..line('/// A property present, with its value.')
    ..block('final class Present<T> extends Omittable<T> {', () {
      w
        ..line('/// The property with [value].')
        ..line('const Present(this.value);')
        ..line()
        ..line('/// The value.')
        ..line('final T value;')
        ..line()
        ..line('@override')
        ..line('bool operator ==(Object other) =>')
        ..line('    other is Present && _deepEquals(value, other.value);')
        ..line()
        ..line('@override')
        ..line('int get hashCode => _deepHash(value);')
        ..line()
        ..line('@override')
        ..line(r"String toString() => 'Present($value)';");
    });
}

/// The field's type as declared.
String fieldType(Codec codec, Field f) => switch (f.presence) {
  Presence.required || Presence.requiredNullable => codec.typeName(f.type),
  Presence.optional => codec.typeName(f.type.asNullable),
  Presence.omittable => 'Omittable<${codec.typeName(f.type.asNullable)}>',
};

/// ` with Equatable` under equatable, else nothing.
String _with(Serializer serializer) =>
    serializer == Serializer.equatable ? ' with Equatable' : '';

/// Writes `Equatable`'s `props`, the values [names] (expressions) of a
/// class, by which it compares and hashes them, lists and maps by content,
/// and writes them.
void _props(CodeWriter w, List<String> names) {
  w
    ..line()
    ..line('@override')
    ..line(
      names.isEmpty
          ? 'List<Object?> get props => const [];'
          : 'List<Object?> get props => [${names.join(', ')}];',
    );
}

/// ` implements A, B` for the [unions] a declaration is a variant of.
String _implements(List<UnionDecl> unions) =>
    unions.isEmpty ? '' : ' implements ${unions.map((u) => u.name).join(', ')}';

void _class(CodeWriter w, Codec codec, ClassDecl c, Serializer serializer) {
  w
    ..doc(c.doc)
    ..deprecated(c.doc);
  final implements = _implements(c.unions);
  final params = [
    for (final f in c.fields)
      if (!f.hasConstant) f,
  ];
  // A key it requires that admits no value: no value is of this class, and
  // what reads that field is never reached past it.
  final never = params
      .where((f) => _isNever(f.type) && f.presence == Presence.required)
      .firstOrNull;
  switch (serializer) {
    case Serializer.plain || Serializer.equatable:
      w.block('final class ${c.name}${_with(serializer)}$implements {', () {
        _constructor(w, c, params);
        _fromJson(w, codec, c, params, never);
        _fields(w, codec, c);
        _toJson(w, codec, c, never);
        _copyWith(w, codec, c, params, never);
        if (serializer == Serializer.equatable) {
          _props(w, [for (final (name, _) in _compared(c, params)) name]);
        } else {
          _equality(w, codec, c, params);
        }
      });
    case Serializer.freezed:
      w
        ..line(_freezed)
        ..block('abstract class ${c.name} with _\$${c.name}$implements {', () {
          _factory(w, codec, c, params);
          w
            ..line()
            ..line('const ${c.name}._();');
          _fromJson(w, codec, c, params, never);
          for (final f in c.fields) {
            if (f.hasConstant) _constant(w, codec, f);
          }
          _toJson(w, codec, c, never, _freezedImported);
        });
  }
}

/// Writes [c]'s constructor, of [params].
void _constructor(CodeWriter w, ClassDecl c, List<Field> params) {
  w.line('/// Creates a [${c.name}].');
  if (params.isEmpty && c.additional == null) {
    w.line('const ${c.name}();');
    return;
  }
  w.block('const ${c.name}({', () {
    for (final f in params) {
      w.line(switch (f.presence) {
        Presence.required ||
        Presence.requiredNullable => 'required this.${f.name},',
        Presence.optional => 'this.${f.name},',
        Presence.omittable => 'this.${f.name} = const Omitted(),',
      });
    }
    if (c.additional != null) w.line('this.additionalProperties = const {},');
  }, '});');
}

/// Writes [c]'s freezed factory constructor, of [params], which declares
/// the fields.
void _factory(CodeWriter w, Codec codec, ClassDecl c, List<Field> params) {
  w.line('/// Creates a [${c.name}].');
  final extra = c.additional;
  if (params.isEmpty && extra == null) {
    w.line('const factory ${c.name}() = _${c.name};');
    return;
  }
  w.block('const factory ${c.name}({', () {
    for (final f in params) {
      w
        ..doc(f.doc)
        ..deprecated(f.doc)
        ..line(switch (f.presence) {
          Presence.required || Presence.requiredNullable =>
            'required ${fieldType(codec, f)} ${f.name},',
          // freezed takes a type without `?` for one that does not admit
          // `null`, and asks for a default.
          Presence.optional when _named(f.type.asNullable) is NeverType =>
            '@Default(null) ${fieldType(codec, f)} ${f.name},',
          Presence.optional => '${fieldType(codec, f)} ${f.name},',
          Presence.omittable =>
            '@Default(Omitted<${codec.typeName(f.type.asNullable)}>()) '
                '${fieldType(codec, f)} ${f.name},',
        });
    }
    if (extra != null) {
      final map = 'Map<String, ${codec.typeName(extra)}>';
      w
        ..line('/// The values of the other keys.')
        ..line(
          '@Default(<String, ${codec.typeName(extra)}>{}) $map additionalProperties,',
        );
    }
  }, '}) = _${c.name};');
}

/// Writes [c]'s `fromJson` and `_decode`.
void _fromJson(
  CodeWriter w,
  Codec codec,
  ClassDecl c,
  List<Field> params,
  Field? never,
) {
  final extra = c.additional;
  w
    ..line()
    ..line('/// Decodes a [${c.name}] from [json], the JSON at [path]; throws')
    ..line(
      '/// [FormatException], saying where, for a value its schema does not',
    )
    ..line('/// admit.')
    ..line("factory ${c.name}.fromJson(Object? json, [String path = r'\$']) =>")
    ..line('    _decode(json, path);')
    ..line();
  codec.use('_object');
  w.block('static ${c.name} _decode(Object? json, String path) {', () {
    w.line('final o = _object(json, path);');
    for (final key in c.shape.forbidden) {
      codec.use('_never');
      final k = dartString(key);
      final pb = '\$path.${dartStringBody(key)}';
      w.line('if (o.containsKey($k)) _never(o[$k], ${Codec.pathOf(pb)});');
    }
    for (final f in c.fields) {
      if (!f.hasConstant) continue;
      codec
        ..use('_required')
        ..use('_fail');
      final key = dartString(f.json);
      final pb = '\$path.${dartStringBody(f.json)}';
      w
        ..line('final ${f.name}\$ = _required(o, $key, path);')
        ..line(
          'if (!(${jsonEqualsCondition('${f.name}\$', f.constant, codec)})) {',
        )
        ..line(
          '  throw _fail(${f.name}\$, ${Codec.pathOf(pb)}, '
          '${dartString(jsonText(f.constant))});',
        )
        ..line('}');
    }
    if (params.isEmpty && extra == null) {
      w.line('return ${c.name}();');
      return;
    }
    if (never != null) {
      codec.use('_required');
      final pb = '\$path.${dartStringBody(never.json)}';
      final read = '_required(o, ${dartString(never.json)}, path)';
      w.line('return ${codec.decode(never.type, read, pb)};');
      return;
    }
    w.block('return ${c.name}(', () {
      for (final f in params) {
        final key = dartString(f.json);
        final pb = '\$path.${dartStringBody(f.json)}';
        final value = switch (f.presence) {
          Presence.required || Presence.requiredNullable => () {
            codec.use('_required');
            return codec.decode(f.type, '_required(o, $key, path)', pb);
          }(),
          Presence.optional =>
            'o.containsKey($key) ? '
                '${codec.decode(f.type, 'o[$key]', pb)} : null',
          Presence.omittable =>
            'o.containsKey($key) ? '
                'Present(${codec.decode(f.type, 'o[$key]', pb)}) : '
                'const Omitted()',
        };
        w.line('${f.name}: $value,');
      }
      if (extra != null) {
        final names = c.fields.map((f) => dartString(f.json)).join(', ');
        final filter = c.fields.isEmpty
            ? ''
            : 'if (!const <String>{$names}.contains(k\$)) ';
        w.line(
          'additionalProperties: {for (final MapEntry(key: k\$, value: v\$) '
          'in o.entries) ${filter}k\$: '
          '${codec.decode(extra, r'v$', r'$path.${k$}')}},',
        );
      }
    }, ');');
  });
}

/// Writes [c]'s fields, and a getter for each value a field always has.
void _fields(CodeWriter w, Codec codec, ClassDecl c) {
  for (final f in c.fields) {
    if (f.hasConstant) {
      _constant(w, codec, f);
      continue;
    }
    w
      ..line()
      ..doc(f.doc)
      ..deprecated(f.doc)
      ..line('final ${fieldType(codec, f)} ${f.name};');
  }
  if (c.additional case final extra?) {
    w
      ..line()
      ..line('/// The values of the other keys.')
      ..line(
        'final Map<String, ${codec.typeName(extra)}> additionalProperties;',
      );
  }
}

/// Writes the getter of [f], a field that always has one value.
void _constant(CodeWriter w, Codec codec, Field f) {
  w
    ..line()
    ..doc(f.doc)
    ..deprecated(f.doc)
    ..line(
      '${codec.typeName(f.type)} get ${f.name} => ${dartConst(f.constant)};',
    );
}

/// Writes [c]'s `toJson`, which reads a field named as one of [hidden], the
/// names that hide its fields in the class, as `this.name`.
void _toJson(
  CodeWriter w,
  Codec codec,
  ClassDecl c,
  Field? never, [
  Set<String> hidden = const {},
]) {
  String read(Field f) => hidden.contains(f.name) ? 'this.${f.name}' : f.name;
  w
    ..line()
    ..line('/// This value as JSON.');
  if (c.unions.isNotEmpty) w.line('@override');
  if (never != null) {
    w.line('Map<String, Object?> toJson() => ${read(never)};');
    return;
  }
  w.block('Map<String, Object?> toJson() => {', () {
    for (final f in c.fields) {
      final key = dartString(f.json);
      if (f.hasConstant) {
        w.line('$key: ${dartConst(f.constant)},');
        continue;
      }
      final self = read(f);
      switch (f.presence) {
        case Presence.required:
        case Presence.requiredNullable:
          w.line('$key: ${codec.encode(f.type, self)},');
        case Presence.optional:
          // A field whose value can only be `null` is written as no key.
          if (_named(f.type) is NeverType) continue;
          if (codec.isIdentity(f.type.nonNull)) {
            w.line('$key: ?$self,');
            continue;
          }
          w.line(
            'if ($self case final ${f.name}\$?) '
            '$key: ${codec.encode(f.type.nonNull, '${f.name}\$')},',
          );
        case Presence.omittable:
          w.line(
            'if ($self case Present(value: final ${f.name}\$)) '
            '$key: ${codec.encode(f.type, '${f.name}\$')},',
          );
      }
    }
    if (c.additional case final extra?) {
      if (codec.isIdentity(extra)) {
        w.line('...additionalProperties,');
      } else {
        w.line(
          'for (final MapEntry(key: k\$, value: v\$) in '
          'additionalProperties.entries) '
          'k\$: ${codec.encode(extra, r'v$')},',
        );
      }
    }
  }, '};');
}

/// Writes [c]'s `copyWith`, of [params].
void _copyWith(
  CodeWriter w,
  Codec codec,
  ClassDecl c,
  List<Field> params,
  Field? never,
) {
  final extra = c.additional;
  w
    ..line()
    ..line('/// A copy with the values given.');
  if (params.isEmpty && extra == null) {
    w.line('${c.name} copyWith() => ${c.name}();');
    return;
  }
  w.block('${c.name} copyWith({', () {
    for (final f in params) {
      w.line(switch (f.presence) {
        Presence.required => '${codec.typeName(f.type.asNullable)} ${f.name},',
        Presence.requiredNullable || Presence.optional =>
          'Omittable<${codec.typeName(f.type.asNullable)}> ${f.name} = '
              'const Omitted(),',
        Presence.omittable => '${fieldType(codec, f)}? ${f.name},',
      });
    }
    if (extra != null) {
      w.line('Map<String, ${codec.typeName(extra)}>? additionalProperties,');
    }
  }, never != null ? '}) => this.${never.name};' : '}) =>');
  if (never != null) return;
  w.indent(() {
    w.block('${c.name}(', () {
      for (final f in params) {
        w.line(switch (f.presence) {
          Presence.required ||
          Presence.omittable => '${f.name}: ${f.name} ?? this.${f.name},',
          Presence.requiredNullable || Presence.optional =>
            '${f.name}: switch (${f.name}) { '
                'Present(:final ${codec.typeName(f.type.asNullable)} '
                'value) => value, '
                'Omitted() => this.${f.name} },',
        });
      }
      if (extra != null) {
        w.line(
          'additionalProperties: additionalProperties ?? '
          'this.additionalProperties,',
        );
      }
    }, ');');
  });
}

/// The fields of [c] its values are compared by, with the types they are
/// compared as: those of [params] a value can have, and the other keys'.
List<(String, DartType)> _compared(ClassDecl c, List<Field> params) => [
  for (final f in params)
    if (!_isNever(f.type))
      (f.name, f.presence == Presence.omittable ? const AnyType() : f.type),
  if (c.additional case final extra?) ('additionalProperties', MapType(extra)),
];

/// Writes [c]'s `==`, `hashCode` and `toString`, of the fields of [params]
/// a value can have.
void _equality(CodeWriter w, Codec codec, ClassDecl c, List<Field> params) {
  final compared = _compared(c, params);
  w
    ..line()
    ..line('@override');
  if (compared.isEmpty) {
    w
      ..line('bool operator ==(Object other) => other is ${c.name};')
      ..line()
      ..line('@override')
      ..line('int get hashCode => ${dartString(c.name)}.hashCode;');
  } else {
    w.line('bool operator ==(Object other) =>');
    w.indent(() {
      w.line('identical(this, other) ||');
      w.line('other is ${c.name} &&');
      for (var i = 0; i < compared.length; i++) {
        final (name, type) = compared[i];
        final last = i == compared.length - 1;
        w.line(
          '    ${codec.equals(type, qualified(name, const {'other'}), 'other.$name')}'
          '${last ? ';' : ' &&'}',
        );
      }
    });
    w
      ..line()
      ..line('@override')
      ..line(
        'int get hashCode => Object.hashAll([${compared.map((e) => codec.hash(e.$2, e.$1)).join(', ')}]);',
      );
  }
  w
    ..line()
    ..line('@override')
    ..line(
      "String toString() => '${dartStringBody(c.name)}(${[for (final (name, _) in compared) '${dartStringBody(name)}: ${interpolated(name)}'].join(', ')})';",
    );
}

void _enum(CodeWriter w, Codec codec, EnumDecl e) {
  w
    ..doc(e.doc)
    ..deprecated(e.doc);
  w.block('enum ${e.name}${_implements(e.unions)} {', () {
    for (var i = 0; i < e.values.length; i++) {
      final v = e.values[i];
      final last = i == e.values.length - 1;
      w.line('${v.name}(${dartValue(v.json)})${last ? ';' : ','}');
    }
    w
      ..line()
      ..line('const ${e.name}(this.json);')
      ..line()
      ..line('/// The value as JSON.')
      ..line('final ${e.valueType} json;')
      ..line()
      ..line(
        '/// Decodes a [${e.name}] from [json], the JSON at [path]; throws',
      )
      ..line(
        '/// [FormatException], saying where, for a value it does not list.',
      )
      ..line(
        "factory ${e.name}.fromJson(Object? json, [String path = r'\$']) =>",
      )
      ..line('    _decode(json, path);')
      ..line();
    codec.use('_fail');
    w.block('static ${e.name} _decode(Object? json, String path) {', () {
      final equal = e.valueType == 'Object'
          ? '_deepEquals(value.json, json)'
          : 'value.json == json';
      w
        ..block('for (final value in values) {', () {
          w.line('if ($equal) return value;');
        })
        ..line(
          "throw _fail(json, path, ${dartString('one of ${e.values.map((v) => jsonText(v.json)).join(', ')}')});",
        );
    });
    w
      ..line()
      ..line('/// This value as JSON.');
    if (e.unions.isNotEmpty) w.line('@override');
    w.line('${e.valueType} toJson() => json;');
  });
}

/// Whether every variant of [u] is an `Equatable` under equatable: a class
/// (an object's, a tuple's, a wrapper), or a union whose variants all are;
/// not an `enum`.
bool _allEquatable(UnionDecl u) =>
    u.variants.isNotEmpty &&
    u.variants.every(
      (v) =>
          !v.direct ||
          switch (v.type) {
            RefType(decl: EnumDecl()) => false,
            RefType(decl: final UnionDecl inner) => _allEquatable(inner),
            _ => true,
          },
    );

void _union(CodeWriter w, Codec codec, UnionDecl u, Serializer serializer) {
  w
    ..doc(u.doc)
    ..deprecated(u.doc);
  // Under equatable, a union whose variants are all `Equatable` is one too,
  // so the union is their one nearest common supertype (`[cat, dog]` is a
  // `List<Pet>`).
  final supertypes = [
    for (final union in u.unions) union.name,
    if (serializer == Serializer.equatable && _allEquatable(u)) 'Equatable',
  ];
  final implements = supertypes.isEmpty
      ? ''
      : ' implements ${supertypes.join(', ')}';
  w.block('sealed class ${u.name}$implements {', () {
    w
      ..line(
        '/// Decodes a [${u.name}] from [json], the JSON at [path]; throws',
      )
      ..line(
        '/// [FormatException], saying where, for a value none of its variants',
      )
      ..line('/// admits.')
      ..line(
        "factory ${u.name}.fromJson(Object? json, [String path = r'\$']) =>",
      )
      ..line('    _decode(json, path);')
      ..line();
    w.block('static ${u.name} _decode(Object? json, String path) {', () {
      _decodeUnion(w, codec, u);
    });
    w
      ..line()
      ..line('/// This value as JSON.');
    if (u.unions.isNotEmpty) w.line('@override');
    w.line('Object? toJson();');
  });
  for (final v in u.variants) {
    if (v.direct) continue;
    w.line();
    _wrapper(w, codec, u, v, serializer);
  }
}

/// Writes [v], the variant of [u] that wraps a value.
void _wrapper(
  CodeWriter w,
  Codec codec,
  UnionDecl u,
  VariantDecl v,
  Serializer serializer,
) {
  final type = codec.typeName(v.type);
  void toJson() {
    w
      ..line()
      ..line('@override')
      ..line('Object? toJson() => ${codec.encode(v.type, 'value')};');
  }

  w.line('/// A [${u.name}] that is a `$type`.');
  switch (serializer) {
    case Serializer.plain || Serializer.equatable:
      final mixin = _with(serializer);
      w.block('final class ${v.name}$mixin implements ${u.name} {', () {
        w
          ..line('/// The variant of [value].')
          ..line('const ${v.name}(this.value);')
          ..line()
          ..line('/// The value.')
          ..line('final $type value;');
        toJson();
        if (serializer == Serializer.equatable) {
          _props(w, ['value']);
          return;
        }
        w
          ..line()
          ..line('@override')
          ..line('bool operator ==(Object other) =>')
          ..line(
            '    identical(this, other) || other is ${v.name} && '
            '${codec.equals(v.type, 'value', 'other.value')};',
          )
          ..line()
          ..line('@override')
          ..line('int get hashCode => ${codec.hash(v.type, 'value')}.hashCode;')
          ..line()
          ..line('@override')
          ..line("String toString() => '${dartStringBody(v.name)}(\$value)';");
      });
    case Serializer.freezed:
      w
        ..line(_freezed)
        ..block(
          'abstract class ${v.name} with _\$${v.name} implements ${u.name} {',
          () {
            w
              ..line('/// The variant of [value].')
              ..block('const factory ${v.name}(', () {
                w
                  ..line('/// The value.')
                  ..line('$type value,');
              }, ') = _${v.name};')
              ..line()
              ..line('const ${v.name}._();');
            toJson();
          },
        );
  }
}

/// Writes [h], a class that holds a value.
void _holder(CodeWriter w, Codec codec, HolderDecl h, Serializer serializer) {
  final type = codec.typeName(h.value);
  void constructor() {
    w
      ..line('/// Creates a [${h.name}] that holds [value].')
      ..line('const ${h.name}(this.value);');
  }

  void fromJson() {
    w
      ..line()
      ..line(
        '/// Decodes a [${h.name}] from [json], the JSON at [path]; throws',
      )
      ..line(
        '/// [FormatException], saying where, for a value its schema does not',
      )
      ..line('/// admit.')
      ..line(
        "factory ${h.name}.fromJson(Object? json, [String path = r'\$']) =>",
      )
      ..line('    _decode(json, path);')
      ..line()
      ..line('static ${h.name} _decode(Object? json, String path) =>')
      ..line('    ${h.name}(${codec.decode(h.value, 'json', r'$path')});');
  }

  void field() {
    w
      ..line()
      ..line('/// The value.')
      ..line('final $type value;');
  }

  void toJson() {
    w
      ..line()
      ..line('/// This value as JSON.')
      ..line('Object? toJson() => ${codec.encode(h.value, 'value')};');
  }

  w
    ..doc(h.doc)
    ..deprecated(h.doc);
  switch (serializer) {
    case Serializer.plain || Serializer.equatable:
      w.block('final class ${h.name}${_with(serializer)} {', () {
        constructor();
        fromJson();
        field();
        toJson();
        if (serializer == Serializer.equatable) {
          _props(w, ['value']);
          return;
        }
        w
          ..line()
          ..line('@override')
          ..line('bool operator ==(Object other) =>')
          ..line(
            '    identical(this, other) || other is ${h.name} && '
            '${codec.equals(h.value, 'value', 'other.value')};',
          )
          ..line()
          ..line('@override')
          ..line(
            'int get hashCode => ${codec.hash(h.value, 'value')}.hashCode;',
          )
          ..line()
          ..line('@override')
          ..line("String toString() => '${dartStringBody(h.name)}(\$value)';");
      });
    case Serializer.freezed:
      w
        ..line(_freezed)
        ..block('abstract class ${h.name} with _\$${h.name} {', () {
          w
            ..line('/// Creates a [${h.name}] that holds [value].')
            ..block('const factory ${h.name}(', () {
              w
                ..line('/// The value.')
                ..line('$type value,');
            }, ') = _${h.name};')
            ..line()
            ..line('const ${h.name}._();');
          fromJson();
          toJson();
        });
  }
}

/// Writes [t], a tuple's class: its items are its fields, `item1`, `item2`,
/// …, and its constructor's positional arguments; its JSON is the array.
void _tuple(CodeWriter w, Codec codec, TupleDecl t, Serializer serializer) {
  final count = t.items.length;
  final names = [for (var i = 1; i <= count; i++) 'item$i'];
  void fromJson() {
    w
      ..line()
      ..line(
        '/// Decodes a [${t.name}] from [json], the JSON at [path]; throws',
      )
      ..line(
        '/// [FormatException], saying where, for a value its schema does not',
      )
      ..line('/// admit.')
      ..line(
        "factory ${t.name}.fromJson(Object? json, [String path = r'\$']) =>",
      )
      ..line('    _decode(json, path);')
      ..line()
      ..line('static ${t.name} _decode(Object? json, String path) =>')
      ..line('    ${codec.decodeTuple(t.name, t.items, 'json', r'$path')};');
  }

  void toJson() {
    final items = [
      for (var i = 0; i < count; i++) codec.encode(t.items[i], names[i]),
    ];
    w
      ..line()
      ..line('/// This value as JSON.');
    if (t.unions.isNotEmpty) w.line('@override');
    w.line('List<Object?> toJson() => [${items.join(', ')}];');
  }

  final implements = _implements(t.unions);
  w
    ..doc(t.doc)
    ..deprecated(t.doc);
  switch (serializer) {
    case Serializer.plain || Serializer.equatable:
      w.block('final class ${t.name}${_with(serializer)}$implements {', () {
        w
          ..line('/// Creates a [${t.name}] of its items.')
          ..line(
            'const ${t.name}(${[for (final n in names) 'this.$n'].join(', ')});',
          );
        fromJson();
        for (var i = 0; i < count; i++) {
          w
            ..line()
            ..line('/// Item ${i + 1}.')
            ..line('final ${codec.typeName(t.items[i])} ${names[i]};');
        }
        toJson();
        if (serializer == Serializer.equatable) {
          _props(w, names);
          return;
        }
        final equal = [
          for (var i = 0; i < count; i++)
            codec.equals(t.items[i], names[i], 'other.${names[i]}'),
        ];
        final hashes = [
          for (var i = 0; i < count; i++) codec.hash(t.items[i], names[i]),
        ];
        w
          ..line()
          ..line('@override')
          ..line('bool operator ==(Object other) =>')
          ..line(
            '    identical(this, other) || other is ${t.name} && '
            '${equal.join(' && ')};',
          )
          ..line()
          ..line('@override')
          ..line('int get hashCode => Object.hashAll([${hashes.join(', ')}]);')
          ..line()
          ..line('@override')
          ..line(
            "String toString() => '${dartStringBody(t.name)}("
            "${[for (final n in names) '\$$n'].join(', ')})';",
          );
      });
    case Serializer.freezed:
      w
        ..line(_freezed)
        ..block('abstract class ${t.name} with _\$${t.name}$implements {', () {
          w
            ..line('/// Creates a [${t.name}] of its items.')
            ..block('const factory ${t.name}(', () {
              for (var i = 0; i < count; i++) {
                w
                  ..line('/// Item ${i + 1}.')
                  ..line('${codec.typeName(t.items[i])} ${names[i]},');
              }
            }, ') = _${t.name};')
            ..line()
            ..line('const ${t.name}._();');
          fromJson();
          toJson();
        });
  }
}

String _wrap(Codec codec, VariantDecl v) => v.direct
    ? '${v.name}._decode(json, path)'
    : '${v.name}(${codec.decode(v.type, 'json', r'$path')})';

void _decodeUnion(CodeWriter w, Codec codec, UnionDecl u) {
  const groups = [
    (Kind.object, 'Map<String, Object?>()'),
    (Kind.array, 'List<Object?>()'),
    (Kind.string, 'String()'),
    (Kind.number, 'num()'),
    (Kind.boolean, 'bool()'),
  ];
  // A variant of binary content or a stream takes no JSON value but a value
  // of its type, which no JSON is: the first variant whose type it is, as
  // `is` tells (a later one of the same type takes none).
  bool given(VariantDecl v) => v.type is BytesType || v.type is StreamType;
  final tested = <String>{};
  for (final v in u.tried) {
    if (!given(v)) continue;
    final type = codec.typeName(v.type);
    if (!tested.add(type)) continue;
    w.line('if (json is $type) return ${_wrap(codec, v)};');
  }
  codec.use('_fail');
  w.block('switch (json) {', () {
    for (final (kind, pattern) in groups) {
      final candidates = [
        for (final v in u.tried)
          if (v.shape.kinds & kind != 0 && !given(v)) v,
      ];
      if (candidates.isEmpty) continue;
      w.line('case $pattern:');
      w.indent(() {
        final discriminator = u.discriminator;
        if (kind == Kind.object && discriminator != null) {
          final named = [
            for (final v in candidates)
              if (v.discriminatorValues.isNotEmpty) v,
          ];
          final fallback = candidates
              .where((v) => v.discriminatorDefault)
              .firstOrNull;
          if (named.isNotEmpty || fallback != null) {
            // The member the value names first, or the one defaultMapping
            // names where no member is named by it; where it does not
            // decode the value, the others, as the discriminator does not
            // change what the schema accepts.
            w.block('switch (json[${dartString(discriminator)}]) {', () {
              void attempt(String pattern, VariantDecl v) {
                w.line('case $pattern:');
                w.line(
                  '  try { return ${_wrap(codec, v)}; } '
                  'on FormatException catch (_) {}',
                );
              }

              for (final v in named) {
                attempt(v.discriminatorValues.map(dartString).join(' || '), v);
              }
              if (fallback != null) attempt('_', fallback);
            });
          }
        }
        for (var i = 0; i < candidates.length; i++) {
          final v = candidates[i];
          final last = i == candidates.length - 1;
          final checks = _checks(codec, v.shape, kind);
          final decode = 'return ${_wrap(codec, v)};';
          if (last) {
            if (checks.isEmpty) {
              w.line(decode);
            } else {
              w.line('if (${checks.join(' && ')}) $decode');
            }
          } else {
            final tryDecode = 'try { $decode } on FormatException catch (_) {}';
            if (checks.isEmpty) {
              w.line(tryDecode);
            } else {
              w.line('if (${checks.join(' && ')}) { $tryDecode }');
            }
          }
        }
      });
    }
  });
  w.line("throw _fail(json, path, ${dartString('a value of ${u.name}')});");
}

/// The checks that tell a value of [shape] from others, quickly.
List<String> _checks(Codec codec, DecodeShape shape, int kind) {
  final checks = <String>[];
  if (kind == Kind.number && shape.kinds & Kind.number == Kind.integer) {
    codec.use('_isInt');
    checks.add('_isInt(json)');
  }
  final literals = shape.literals;
  if (literals != null && kind != Kind.object && kind != Kind.array) {
    final ofKind = [
      for (final v in literals)
        if (Kind.of(v) & kind != 0) v,
    ];
    if (ofKind.isNotEmpty) {
      checks.add(
        'const <Object?>{${ofKind.map(dartValue).join(', ')}}.contains(json)',
      );
    }
  }
  if (kind == Kind.object) {
    for (final key in shape.required) {
      if (shape.fixed.containsKey(key)) continue;
      checks.add('json.containsKey(${dartString(key)})');
    }
    for (final entry in shape.fixed.entries) {
      checks.add(
        jsonEqualsCondition(
          'json[${dartString(entry.key)}]',
          entry.value,
          codec,
        ),
      );
    }
    final allowed = shape.allowed;
    if (allowed != null) {
      checks.add(
        'json.keys.every(const <String>{${allowed.map(dartString).join(', ')}}.contains)',
      );
    }
    // A closed object forbids no key but by those it allows.
    for (final key in shape.forbidden) {
      checks.add('!json.containsKey(${dartString(key)})');
    }
  }
  return checks;
}
