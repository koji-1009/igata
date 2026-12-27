/// Decoding and encoding expressions for Dart types, and the private
/// helpers they call.
library;

import '../ir/nominal_ir.dart';
import 'code_writer.dart';

/// Writes the expressions that decode JSON to a type and encode a value of
/// it to JSON, in one library.
final class Codec({
  /// Whether the expressions are in the models library, whose private
  /// decoders take a path, rather than another one, which calls `fromJson`.
  required final bool inModels,
}) {
  final Set<String> _used = {};
  int _fresh = 0;

  /// Whether `dart:typed_data` is needed.
  bool usesBytes = false;

  /// The runtime's types named: `IgataBinaryContent`, `IgataServerSentEvent`.
  final Set<String> runtimeTypes = {};

  /// Notes that [helper] is called.
  void use(String helper) => _used.add(helper);

  /// Private functions the expressions call that are written for them, by
  /// name: the shapes a multipart or form response is read by.
  final Map<String, String> functions = {};

  String _name(String base) => '$base${++_fresh}';

  /// The Dart type [type] is written as.
  String typeName(DartType type) {
    final q = type.nullable ? '?' : '';
    switch (type) {
      case AnyType():
        return 'Object$q';
      case NeverType():
        return type.nullable ? 'Null' : 'Never';
      case PrimType(:final prim):
        return '${prim.dart}$q';
      case BytesType(:final received):
        if (received) {
          usesBytes = true;
          return 'Uint8List$q';
        }
        runtimeTypes.add('IgataBinaryContent');
        return 'IgataBinaryContent$q';
      case ListType(:final item):
        return 'List<${typeName(item)}>$q';
      case StreamType(:final item, :final headers):
        if (item == null) {
          runtimeTypes.add('IgataServerSentEvent');
          return 'Stream<IgataServerSentEvent>$q';
        }
        if (headers.isEmpty) return 'Stream<${typeName(item)}>$q';
        final fields = [
          '${typeName(item)} value',
          for (final (name, type) in headers) '${typeName(type)} $name',
        ];
        return 'Stream<({${fields.join(', ')}})>$q';
      case MapType(:final value):
        return 'Map<String, ${typeName(value)}>$q';
      case RefType(decl: AliasDecl(inlined: true, :final target)):
        return typeName(type.nullable ? target.asNullable : target.nonNull);
      case RefType(:final decl):
        // A typedef that admits `null` says so itself: without it, it is the
        // type it names.
        if (decl is AliasDecl && decl.target.nullable) {
          return type.nullable ? decl.name : typeName(_nonNull(type));
        }
        return '${decl.name}$q';
    }
  }

  /// The expression for a path body [pathBody] (inside single quotes).
  static String pathOf(String pathBody) =>
      pathBody == r'$path' ? 'path' : "'$pathBody'";

  /// An expression decoding [json] (an expression) to [type]; [pathBody] is
  /// the path's string literal body, for messages. Where [json] is known not
  /// to be `null` ([notNull]), it does not ask whether it is.
  String decode(
    DartType type,
    String json,
    String pathBody, {
    bool notNull = false,
  }) {
    final path = pathOf(pathBody);
    if (type.nullable && type is! AnyType) {
      final inner = _nonNull(type);
      if (inner is NeverType) {
        use('_null');
        return '_null($json, $path)';
      }
      if (notNull) return decode(inner, json, pathBody);
      final v = _name('v');
      return 'switch ($json) { null => null, final $v => '
          '${decode(inner, v, pathBody)} }';
    }
    switch (type) {
      case AnyType():
        if (type.nullable) return json;
        use('_notNull');
        return '_notNull($json, $path)';
      case NeverType():
        use('_never');
        return '_never($json, $path)';
      case PrimType(:final prim):
        final helper = switch (prim) {
          Prim.string => '_string',
          Prim.integer => '_int',
          Prim.number => '_num',
          Prim.float => '_double',
          Prim.boolean => '_bool',
        };
        use(helper);
        return '$helper($json, $path)';
      // A request's (`IgataBinaryContent`), which `fromJson` takes as they are,
      // or a multipart response's part's (`Uint8List`): a response's bytes
      // body is never decoded.
      case BytesType(:final received):
        final helper = received ? '_bytes' : '_binary';
        // The helper names the type, which nothing else may.
        typeName(type);
        use(helper);
        return '$helper($json, $path)';
      // No JSON is a stream: a union decodes one where it has tested the
      // type, which promotes it.
      case StreamType():
        return json;
      case ListType(:final item):
        use('_array');
        if (item is AnyType && item.nullable) return '_array($json, $path)';
        final i = _name('i');
        final e = _name('e');
        // Every other item's decoding says where it is.
        final itemCode = decode(item, e, '$pathBody[\$$i]');
        return '[for (final ($i, $e) in _array($json, $path).indexed) '
            '$itemCode]';
      case MapType(:final value):
        use('_object');
        if (value is AnyType && value.nullable) {
          return '_object($json, $path)';
        }
        final k = _name('k');
        final v = _name('v');
        final valueCode = decode(value, v, '$pathBody.\$$k');
        return '{for (final MapEntry(key: $k, value: $v) in '
            '_object($json, $path).entries) '
            '$k: $valueCode}';
      case RefType(:final decl):
        if (decl is AliasDecl) {
          return decode(_nonNull(decl.target), json, pathBody);
        }
        if (inModels) return '${decl.name}._decode($json, $path)';
        return pathBody == r'\$'
            ? '${decl.name}.fromJson($json)'
            : '${decl.name}.fromJson($json, $path)';
    }
  }

  /// An expression decoding [json] (an expression), an array of one item
  /// of each of [items], to [className], made with them by position;
  /// [pathBody] as [decode]'s.
  String decodeTuple(
    String className,
    List<DartType> items,
    String json,
    String pathBody,
  ) {
    final path = pathOf(pathBody);
    use('_array');
    use('_fail');
    final names = [for (var i = 0; i < items.length; i++) _name('a')];
    final l = _name('l');
    final decoded = [
      for (var i = 0; i < items.length; i++)
        decode(items[i], names[i], '$pathBody[$i]'),
    ];
    return 'switch (_array($json, $path)) { '
        '[${names.map((n) => 'final $n').join(', ')}] => '
        '$className(${decoded.join(', ')}), '
        "final $l => throw _fail($l, $path, 'an array of "
        "${items.length} item${items.length == 1 ? '' : 's'}') }";
  }

  static DartType _nonNull(DartType type) {
    if (type is RefType) {
      final decl = type.decl;
      if (decl is AliasDecl && decl.target.nullable) {
        return _nonNull(decl.target);
      }
    }
    return type.nonNull;
  }

  /// Whether a value of [type] is its own JSON.
  bool isIdentity(DartType type) => switch (type) {
    AnyType() ||
    NeverType() ||
    PrimType() ||
    BytesType() ||
    StreamType() => true,
    ListType(:final item) => isIdentity(item),
    MapType(:final value) => isIdentity(value),
    RefType(:final decl) => decl is AliasDecl && isIdentity(decl.target),
  };

  /// An expression encoding [value] (an expression of [type]) to JSON.
  String encode(DartType type, String value) {
    if (isIdentity(type)) return value;
    if (type.nullable) {
      final w = _name('w');
      return 'switch ($value) { null => null, final $w => '
          '${encode(_nonNull(type), w)} }';
    }
    switch (type) {
      case ListType(:final item):
        final e = _name('e');
        return '[for (final $e in $value) ${encode(item, e)}]';
      case MapType(value: final item):
        final k = _name('k');
        final x = _name('x');
        return '{for (final MapEntry(key: $k, value: $x) in $value.entries) '
            '$k: ${encode(item, x)}}';
      case RefType(:final decl):
        if (decl is AliasDecl) return encode(_nonNull(decl.target), value);
        return '$value.toJson()';
      default:
        return value;
    }
  }

  /// Whether values of [type] are compared by their contents.
  static bool deep(DartType type) => switch (type) {
    AnyType() || ListType() || MapType() => true,
    // `IgataBinaryContent` compares its bytes itself.
    BytesType(:final received) => received,
    RefType(:final decl) => decl is AliasDecl && deep(decl.target),
    _ => false,
  };

  /// An expression comparing [a] and [b] of [type].
  String equals(DartType type, String a, String b) {
    if (deep(type)) {
      use('_deepEquals');
      return '_deepEquals($a, $b)';
    }
    return '$a == $b';
  }

  /// An expression hashing [value] of [type].
  String hash(DartType type, String value) {
    if (deep(type)) {
      use('_deepHash');
      return '_deepHash($value)';
    }
    return value;
  }

  /// Writes the private helpers the expressions call.
  void writeHelpers(CodeWriter w) {
    final used = {..._used};
    // Helpers call others.
    for (final h in [
      '_string', '_int', '_num', '_double', '_bool', '_binary', '_bytes', //
      '_never',
      '_null', '_notNull', '_object', '_array', '_isInt',
    ]) {
      if (used.contains(h) && h != '_isInt') used.add('_fail');
    }
    if (used.contains('_required')) used.add('_fail');
    if (used.contains('_fail')) used.add('_describe');
    if (used.contains('_deepHash') || used.contains('_deepEquals')) {
      used
        ..add('_deepHash')
        ..add('_deepEquals');
    }
    for (final (name, lines) in _helpers) {
      if (!used.contains(name)) continue;
      w.line();
      lines.forEach(w.line);
    }
    for (final function in functions.values) {
      w
        ..line()
        ..line(function);
    }
  }
}

const _helpers = <(String, List<String>)>[
  (
    '_fail',
    [
      'FormatException _fail(Object? json, String path, String expected) =>',
      "    FormatException('\$path: expected \$expected, got \${_describe(json)}');",
    ],
  ),
  (
    '_describe',
    [
      'String _describe(Object? json) => switch (json) {',
      "  null => 'null',",
      "  bool() => 'a boolean',",
      "  num() => 'a number',",
      "  String() => 'a string',",
      "  List<Object?>() => 'an array',",
      "  Map<String, Object?>() => 'an object',",
      "  _ => 'a \${json.runtimeType}',",
      '};',
    ],
  ),
  (
    '_string',
    [
      'String _string(Object? json, String path) =>',
      "    json is String ? json : throw _fail(json, path, 'a string');",
    ],
  ),
  (
    '_int',
    [
      'int _int(Object? json, String path) {',
      '  if (json is int) return json;',
      '  if (json is double &&',
      '      json == json.truncateToDouble() &&',
      '      json >= -9223372036854775808.0 &&',
      '      json < 9223372036854775808.0) {',
      '    return json.toInt();',
      '  }',
      "  throw _fail(json, path, 'an integer');",
      '}',
    ],
  ),
  (
    '_isInt',
    [
      'bool _isInt(Object? json) =>',
      '    json is int ||',
      '    (json is double &&',
      '        json == json.truncateToDouble() &&',
      '        json >= -9223372036854775808.0 &&',
      '        json < 9223372036854775808.0);',
    ],
  ),
  (
    '_num',
    [
      'num _num(Object? json, String path) =>',
      "    json is num ? json : throw _fail(json, path, 'a number');",
    ],
  ),
  (
    '_double',
    [
      'double _double(Object? json, String path) =>',
      "    json is num ? json.toDouble() : throw _fail(json, path, 'a number');",
    ],
  ),
  (
    '_bool',
    [
      'bool _bool(Object? json, String path) =>',
      "    json is bool ? json : throw _fail(json, path, 'a boolean');",
    ],
  ),
  (
    '_binary',
    [
      'IgataBinaryContent _binary(Object? json, String path) =>',
      "    json is IgataBinaryContent ? json : throw _fail(json, path, 'binary content');",
    ],
  ),
  (
    '_bytes',
    [
      'Uint8List _bytes(Object? json, String path) =>',
      "    json is Uint8List ? json : throw _fail(json, path, 'bytes');",
    ],
  ),
  (
    '_never',
    [
      "Never _never(Object? json, String path) => throw _fail(json, path, 'no value');",
    ],
  ),
  (
    '_null',
    [
      'Null _null(Object? json, String path) =>',
      "    json == null ? null : throw _fail(json, path, 'null');",
    ],
  ),
  (
    '_notNull',
    [
      'Object _notNull(Object? json, String path) =>',
      "    json ?? (throw _fail(json, path, 'a value'));",
    ],
  ),
  (
    '_object',
    [
      'Map<String, Object?> _object(Object? json, String path) =>',
      '    json is Map<String, Object?>',
      '        ? json',
      "        : throw _fail(json, path, 'an object');",
    ],
  ),
  (
    '_array',
    [
      'List<Object?> _array(Object? json, String path) =>',
      "    json is List<Object?> ? json : throw _fail(json, path, 'an array');",
    ],
  ),
  (
    '_required',
    [
      'Object? _required(Map<String, Object?> json, String key, String path) {',
      '  if (json.containsKey(key)) return json[key];',
      "  throw FormatException('\$path: missing required key \$key');",
      '}',
    ],
  ),
  (
    '_keep',
    [
      '/// What unions were decoded to, where that may take several variants, by',
      '/// type and path: the JSON, and its value or failure. The variants tried in',
      '/// turn around them read them again. `null` outside of such a union.',
      'Map<(Type, String), (Object?, Object)>? _decoded;',
      '',
      '/// [json] at [path] as [decode] decodes it, a union inside no other that',
      '/// keeps what it decodes.',
      'IgataT _outermost<IgataT>(',
      '  IgataT Function(Object? json, String path) decode,',
      '  Object? json,',
      '  String path,',
      ') {',
      '  _decoded = {};',
      '  try {',
      '    return decode(json, path);',
      '  } finally {',
      '    _decoded = null;',
      '  }',
      '}',
      '',
      '/// [value], what [json] at [path] is as a [type], or its failure, kept.',
      'IgataT _keep<IgataT extends Object>(Type type, Object? json, String path, IgataT value) {',
      '  _decoded![(type, path)] = (json, value);',
      '  return value;',
      '}',
      '',
      '/// The value kept of [json] at [path] as a [type], if any; throws its',
      '/// failure.',
      'Object? _kept(Type type, Object? json, String path) {',
      '  if (_decoded!.isEmpty) return null;',
      '  if (_decoded![(type, path)] case (final of, final value)',
      '      when identical(of, json)) {',
      '    return value is FormatException ? throw value : value;',
      '  }',
      '  return null;',
      '}',
    ],
  ),
  (
    '_deepEquals',
    [
      'bool _deepEquals(Object? a, Object? b) {',
      '  if (identical(a, b)) return true;',
      '  if (a is List<Object?> && b is List<Object?>) {',
      '    if (a.length != b.length) return false;',
      '    for (var i = 0; i < a.length; i++) {',
      '      if (!_deepEquals(a[i], b[i])) return false;',
      '    }',
      '    return true;',
      '  }',
      '  if (a is Map<String, Object?> && b is Map<String, Object?>) {',
      '    if (a.length != b.length) return false;',
      '    for (final entry in a.entries) {',
      '      if (!b.containsKey(entry.key) ||',
      '          !_deepEquals(entry.value, b[entry.key])) {',
      '        return false;',
      '      }',
      '    }',
      '    return true;',
      '  }',
      '  return a == b;',
      '}',
    ],
  ),
  (
    '_deepHash',
    [
      'int _deepHash(Object? value) => switch (value) {',
      '  List<Object?>() => Object.hashAll(value.map(_deepHash)),',
      '  Map<String, Object?>() => Object.hashAllUnordered(',
      '    value.entries.map((e) => Object.hash(e.key, _deepHash(e.value))),',
      '  ),',
      '  _ => value.hashCode,',
      '};',
    ],
  ),
];

/// A JSON value's check as a Dart condition on [json]: equal to [value].
String jsonEqualsCondition(String json, Object? value, Codec codec) {
  if (value is List<Object?> || value is Map<String, Object?>) {
    codec.use('_deepEquals');
    return '_deepEquals($json, ${dartConst(value)})';
  }
  return '$json == ${dartValue(value)}';
}

/// [value] as a `const` expression where it is a list or map.
String dartConst(Object? value) =>
    value is List<Object?> || value is Map<String, Object?>
    ? 'const ${dartValue(value)}'
    : dartValue(value);
