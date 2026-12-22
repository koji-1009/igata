/// An object's class: its constructor, `fromJson`, fields, `toJson`,
/// `copyWith` and equality, or freezed's factory.
library;

import '../../ir/nominal_ir.dart';
import '../../ir/semantics_ir.dart';
import '../../options.dart';
import '../code_writer.dart';
import '../codec.dart';
import 'shared.dart';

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

/// The field's type as declared.
String _fieldType(Codec codec, Field f) => switch (f.presence) {
  Presence.required || Presence.requiredNullable => codec.typeName(f.type),
  Presence.optional => codec.typeName(f.type.asNullable),
  Presence.omittable => 'IgataOmittable<${codec.typeName(f.type.asNullable)}>',
};

/// Writes [c], an object's class.
void writeClass(CodeWriter w, Codec codec, ClassDecl c, Serializer serializer) {
  w
    ..doc(c.doc)
    ..deprecated(c.doc);
  final implements = implementsClause(c.unions);
  final params = [
    for (final f in c.fields)
      if (!f.hasConstant) f,
  ];
  // A key it requires that admits no value: no value is of this class, and
  // what reads that field is never reached past it.
  final never = params
      .where((f) => f.type.isNever && f.presence == Presence.required)
      .firstOrNull;
  switch (serializer) {
    case Serializer.plain || Serializer.equatable:
      w.block('final class ${c.name}${withMixin(serializer)}$implements {', () {
        _constructor(w, c, params);
        _fromJson(w, codec, c, params, never);
        _fields(w, codec, c);
        _toJson(w, codec, c, never);
        _copyWith(w, codec, c, params, never);
        if (serializer == Serializer.equatable) {
          writeProps(w, [for (final (name, _) in _compared(c, params)) name]);
        } else {
          _equality(w, codec, c, params);
        }
      });
    case Serializer.freezed:
      w
        ..line(freezedAnnotation)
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
        Presence.omittable => 'this.${f.name} = const IgataOmitted(),',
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
            'required ${_fieldType(codec, f)} ${f.name},',
          Presence.optional => '${_fieldType(codec, f)} ${f.name},',
          Presence.omittable =>
            '@Default(IgataOmitted<${codec.typeName(f.type.asNullable)}>()) '
                '${_fieldType(codec, f)} ${f.name},',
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
                'IgataPresent(${codec.decode(f.type, 'o[$key]', pb)}) : '
                'const IgataOmitted()',
        };
        w.line('${f.name}: $value,');
      }
      if (extra != null) {
        w.line(
          'additionalProperties: {for (final MapEntry(key: k\$, value: v\$) '
          'in o.entries) ${_undeclared(c)}k\$: '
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
      ..line('final ${_fieldType(codec, f)} ${f.name};');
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
            'if ($self case IgataPresent(value: final ${f.name}\$)) '
            '$key: ${codec.encode(f.type, '${f.name}\$')},',
          );
      }
    }
    if (c.additional case final extra?) {
      w.line(
        'for (final MapEntry(key: k\$, value: v\$) in '
        'additionalProperties.entries) '
        '${_undeclared(c)}k\$: ${codec.encode(extra, r'v$')},',
      );
    }
  }, '};');
}

/// The condition of a collection that `k$`, a key of an object, is none of
/// [c]'s fields'.
String _undeclared(ClassDecl c) {
  if (c.fields.isEmpty) return '';
  final names = c.fields.map((f) => dartString(f.json)).join(', ');
  return 'if (!const <String>{$names}.contains(k\$)) ';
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
          'IgataOmittable<${codec.typeName(f.type.asNullable)}> ${f.name} = '
              'const IgataOmitted(),',
        Presence.omittable => '${_fieldType(codec, f)}? ${f.name},',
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
                'IgataPresent(:final ${codec.typeName(f.type.asNullable)} '
                'value) => value, '
                'IgataOmitted() => this.${f.name} },',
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
    if (!f.type.isNever)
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
