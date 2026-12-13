/// A sealed union: how it decodes a value, and the variants that wrap one.
library;

import '../../ir/nominal_ir.dart';
import '../../ir/semantics_ir.dart';
import '../../options.dart';
import '../code_writer.dart';
import '../codec.dart';
import 'shared.dart';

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

/// Writes [u], a sealed union, and the variants that wrap a value.
void writeUnion(CodeWriter w, Codec codec, UnionDecl u, Serializer serializer) {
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
      final mixin = withMixin(serializer);
      w.block('final class ${v.name}$mixin implements ${u.name} {', () {
        w
          ..line('/// The variant of [value].')
          ..line('const ${v.name}(this.value);')
          ..line()
          ..line('/// The value.')
          ..line('final $type value;');
        toJson();
        if (serializer == Serializer.equatable) {
          writeProps(w, ['value']);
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
        ..line(freezedAnnotation)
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
