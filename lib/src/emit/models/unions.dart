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
      if (u.keepsDecoded) {
        codec.use('_keep');
        w
          ..line(
            'if (_decoded == null) return _outermost(_decode, json, path);',
          )
          ..line('final kept = _kept(${u.name}, json, path);')
          ..line('if (kept is ${u.name}) return kept;');
      }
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
        // No value is made of a variant that holds none.
        if (v.type.isNever) return;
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

/// [v] decoded from `json`, which is of a kind it takes, not `null`.
String _wrap(Codec codec, VariantDecl v) => v.direct
    ? '${v.name}._decode(json, path)'
    : '${v.name}(${codec.decode(v.type, 'json', r'$path', notNull: true)})';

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
  // A variant that admits `null` is a body's: a schema's union that admits it
  // is nullable itself.
  final admitsNull = u.tried.where((v) => v.type.nullable).firstOrNull;
  w.block('switch (json) {', () {
    if (admitsNull != null) {
      w
        ..line('case null:')
        ..line('  return ${admitsNull.name}(null);');
    }
    for (final (kind, pattern) in groups) {
      final candidates = [
        for (final v in u.tried)
          if (v.shape.kinds & kind != 0 && !given(v)) v,
      ];
      if (candidates.isEmpty) continue;
      w
        ..line('case $pattern:')
        ..indent(() {
          if (candidates case [final only]) {
            // The one variant of a kind is it, and says why where it fails.
            // A closed class does not look for other keys: an object that has
            // one is no value of the union, so that where the union is in
            // another's member, that one goes on to its next.
            final decode = 'return ${_wrap(codec, only)};';
            final checks = [
              ..._kindChecks(codec, only.shape, kind),
              if (kind == Kind.object) ..._allowedChecks(only.shape),
            ];
            w.line(_when(checks, decode));
          } else {
            _decodeAmong(w, codec, u, candidates, kind);
          }
        });
    }
  });
  w.line("throw _fail(json, path, ${dartString('a value of ${u.name}')});");
}

/// Writes how a value of [kind] is decoded as one of [candidates], the
/// variants of [u] that take it: the one the discriminator names first, then
/// each whose checks it passes, in turn. Where none decodes it, it fails as
/// the one named did, or else as the last one tried.
void _decodeAmong(
  CodeWriter w,
  Codec codec,
  UnionDecl u,
  List<VariantDecl> candidates,
  int kind,
) {
  final checks = [for (final v in candidates) _checks(codec, v.shape, kind)];
  // Where the union keeps what it decodes, what the first one tried decodes
  // need not be: decoded again, it is tried as that one alone.
  String kept(String value) =>
      u.keepsDecoded ? '_keep(${u.name}, json, path, $value)' : value;
  String attempt(String value, String caught) =>
      'try { return $value; } on FormatException catch $caught';
  const keep = '(e) { failure = e; }';
  const drop = '(_) {}';
  // Throws `failure`, where there is one: [always], where one candidate is
  // tried whatever the value is.
  void throwFailure({required bool always}) => w.line(
    '${always ? '' : 'if (failure != null) '}throw ${kept('failure')};',
  );

  bool named(VariantDecl v) =>
      v.discriminatorValues.isNotEmpty || v.discriminatorDefault;
  if (kind != Kind.object || !candidates.any(named)) {
    // The last one's failure is thrown as it is, but where it is kept or the
    // last may not be tried.
    final keeps = u.keepsDecoded || checks.last.isNotEmpty;
    if (keeps) w.line('FormatException? failure;');
    for (final (i, v) in candidates.indexed) {
      final value = i == 0 ? _wrap(codec, v) : kept(_wrap(codec, v));
      final statement = i == candidates.length - 1 && !u.keepsDecoded
          ? 'return $value;'
          : attempt(value, keeps ? keep : drop);
      w.line(_when(checks[i], statement));
    }
    if (keeps) throwFailure(always: checks.any((c) => c.isEmpty));
    return;
  }

  // The member the value names, or the one defaultMapping names where no
  // member is named by it; where it does not decode the value, the others,
  // as the discriminator does not change what the schema accepts.
  w
    ..line('var named = -1;')
    ..line('FormatException? failure;');
  final fallback = [
    for (final (i, v) in candidates.indexed)
      if (v.discriminatorDefault) i,
  ];
  // The values, by the candidates each names: several, where one member is met
  // with the members of another union.
  final byNamed = <String, (List<int>, List<String>)>{};
  for (final value in {for (final v in candidates) ...v.discriminatorValues}) {
    final of = [
      for (final (i, v) in candidates.indexed)
        if (v.discriminatorValues.contains(value)) i,
    ];
    (byNamed['$of'] ??= (of, [])).$2.add(value);
  }
  w.block('switch (json[${dartString(u.discriminator!)}]) {', () {
    // The first of [of] whose checks the value passes, else the last.
    void first(String pattern, List<int> of) {
      w.line('case $pattern:');
      final last = of.firstWhere(
        (i) => checks[i].isEmpty,
        orElse: () => of.last,
      );
      for (final i in of.takeWhile((i) => i != last)) {
        w
          ..line('  if (${checks[i].join(' && ')}) {')
          ..line('    named = $i;')
          ..line('    ${attempt(_wrap(codec, candidates[i]), keep)}')
          ..line('    break;')
          ..line('  }');
      }
      w
        ..line('  named = $last;')
        ..line('  ${attempt(_wrap(codec, candidates[last]), keep)}');
    }

    for (final (of, values) in byNamed.values) {
      first(values.map(dartString).join(' || '), of);
    }
    if (fallback.isNotEmpty) first('_', fallback);
  });
  for (final (i, v) in candidates.indexed) {
    w.line(
      _when(
        [if (named(v)) 'named != $i', ...checks[i]],
        attempt(
          kept(_wrap(codec, v)),
          fallback.isNotEmpty ? drop : '(e) { if (named < 0) failure = e; }',
        ),
      ),
    );
  }
  throwFailure(always: fallback.isNotEmpty);
}

/// [statement] where [conditions] hold.
String _when(List<String> conditions, String statement) => conditions.isEmpty
    ? statement
    : 'if (${conditions.join(' && ')}) '
          '${statement.startsWith('try') ? '{ $statement }' : statement}';

/// The check that a value of [kind] is of the kinds of [shape]: an integer,
/// a kind of its own, is a number too.
List<String> _kindChecks(Codec codec, DecodeShape shape, int kind) {
  if (kind != Kind.number || shape.kinds & Kind.number != Kind.integer) {
    return const [];
  }
  codec.use('_isInt');
  return const ['_isInt(json)'];
}

/// The check that an object has no key but those [shape] allows, where it is
/// closed.
List<String> _allowedChecks(DecodeShape shape) => [
  if (shape.allowed case final allowed?)
    'json.keys.every(const <String>{${allowed.map(dartString).join(', ')}}.contains)',
];

/// The checks that tell a value of [shape] from others, quickly.
List<String> _checks(Codec codec, DecodeShape shape, int kind) {
  final checks = [..._kindChecks(codec, shape, kind)];
  final literals = shape.literals;
  if (literals != null && kind != Kind.object && kind != Kind.array) {
    final ofKind = [
      for (final v in literals)
        if (Kind.of(v) & kind != 0) v,
    ];
    if (ofKind.isNotEmpty) {
      final values = ofKind.map(dartValue).join(', ');
      // A constant set holds no double.
      checks.add(
        'const <Object?>${ofKind.any((v) => v is double) ? '[$values]' : '{$values}'}'
        '.contains(json)',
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
    checks.addAll(_allowedChecks(shape));
    // A closed object forbids no key but by those it allows.
    for (final key in shape.forbidden) {
      checks.add('!json.containsKey(${dartString(key)})');
    }
  }
  return checks;
}
