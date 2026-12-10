/// Dart names for schemas, properties, values and operations.
library;

/// The words of [raw]: runs of ASCII letters and digits; `+1` and `-1` are
/// `plus1` and `minus1`.
List<String> words(String raw) {
  final out = <String>[];
  if (raw.length > 1 && _isDigit(raw.codeUnitAt(1))) {
    final sign = raw.codeUnitAt(0);
    if (sign == 0x2b) out.add('plus');
    if (sign == 0x2d) out.add('minus');
  }
  var start = -1;
  for (var i = 0; i < raw.length; i++) {
    final c = raw.codeUnitAt(i);
    final inWord = _isUpper(c) || _isLower(c) || _isDigit(c);
    if (inWord && start < 0) start = i;
    if (!inWord && start >= 0) {
      out.add(raw.substring(start, i));
      start = -1;
    }
  }
  if (start >= 0) out.add(raw.substring(start));
  return out;
}

/// [raw] in PascalCase: `simple-user` is `SimpleUser`; one that starts with a
/// digit gets `$` (`$200Response`), and one without letters or digits is `$`.
String pascalCase(String raw) {
  final out = StringBuffer();
  for (final word in words(raw)) {
    out
      ..write(word[0].toUpperCase())
      ..write(word.substring(1));
  }
  final name = out.toString();
  if (name.isEmpty) return r'$';
  return _isDigit(name.codeUnitAt(0)) ? '\$$name' : name;
}

/// [raw] in lowerCamelCase: `user_id` is `userId`, `ID` is `id`,
/// `HTMLBody` is `htmlBody`.
String camelCase(String raw) {
  final parts = words(raw);
  if (parts.isEmpty) return r'$';
  final out = StringBuffer(_lowerFirst(parts.first));
  for (final word in parts.skip(1)) {
    out
      ..write(word[0].toUpperCase())
      ..write(word.substring(1));
  }
  final name = out.toString();
  return _isDigit(name.codeUnitAt(0)) ? '\$$name' : name;
}

/// The leading capitals of [word] in lower case, but the last one before a
/// lower-case letter: `HTMLBody` is `htmlBody`, `ID` is `id`.
String _lowerFirst(String word) {
  var upper = 0;
  while (upper < word.length && _isUpper(word.codeUnitAt(upper))) {
    upper++;
  }
  if (upper == 0) return word;
  if (upper == word.length) return word.toLowerCase();
  final keep = upper > 1 && _isLower(word.codeUnitAt(upper))
      ? upper - 1
      : upper;
  return word.substring(0, keep).toLowerCase() + word.substring(keep);
}

bool _isUpper(int c) => c >= 0x41 && c <= 0x5a;

bool _isLower(int c) => c >= 0x61 && c <= 0x7a;

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

/// Words Dart reserves, which no identifier may be.
const reservedWords = {
  'assert', 'break', 'case', 'catch', 'class', 'const', 'continue', //
  'default', 'do', 'else', 'enum', 'extends', 'false', 'final', 'finally',
  'for', 'if', 'in', 'is', 'new', 'null', 'rethrow', 'return', 'super',
  'switch', 'this', 'throw', 'true', 'try', 'var', 'void', 'while', 'with',
  // Not reserved, but types the generated code names in member scope.
  'dynamic', 'int', 'double', 'num', 'bool', 'await', 'yield',
};

/// Names a member of a generated class must not take: the class's own
/// members, `Object`'s, `identical`, which its `==` calls, and `override`,
/// which its members are annotated with.
const reservedMembers = {
  'hashCode', 'runtimeType', 'toString', 'noSuchMethod', 'toJson', //
  'fromJson', 'copyWith', 'identical', 'override',
};

/// Names a value of a generated enum must not take.
const reservedEnumValues = {
  'values', 'index', 'hashCode', 'runtimeType', 'toString', //
  'noSuchMethod', 'json', 'toJson', 'fromJson', 'compareTo', 'override',
};

/// Type names the generated libraries refer to, which no declaration in
/// them may take.
const reservedTypes = {
  'Object', 'String', 'List', 'Map', 'MapEntry', 'Never', 'Null', //
  'FormatException', 'Uint8List', 'Iterable', 'Future', 'FutureOr', 'Uri',
  'Deprecated', 'Function', 'Record', 'Enum', 'StateError', 'Set',
  'UnsupportedError', 'ArgumentError', 'Exception', 'StringBuffer', 'Type',
  'Stream',
  // The runtime's (client.dart).
  'ApiClient', 'ApiOperation', 'QueryOperation', 'MutationOperation',
  'ApiDispatcher', 'FakeApiClient', 'ApiStatusException',
  'ResponseBodyException', 'ResponseHeaderException', 'PathParameterError',
  'RawRequest', 'RawResponse', 'HttpFetch', 'MultipartPart', 'BinaryContent',
  'ServerSentEvent', 'RequestParameterException', 'RequestBodyException',
  // The models'.
  'Omittable', 'Omitted', 'Present',
};

/// The names freezed's code declares beside a type `N`: `NPatterns`, and
/// `NCopyWith` and `NCopyWithImpl`, as the mixin `_$M` of a type `M` named
/// so would be named as `N`'s `_$NCopyWith` and `_$NCopyWithImpl`.
const freezedSuffixes = ['Patterns', 'CopyWith', 'CopyWithImpl'];

/// The type names freezed's code and the freezed models read from their
/// imports, and freezed's type parameter.
const freezedTypes = {
  'Freezed', 'Default', 'JsonKey', 'DeepCollectionEquality', //
  'EqualUnmodifiableListView', 'EqualUnmodifiableMapView', 'TResult',
};

/// The names freezed's code for a class reads where its fields are in
/// scope, or declares beside them: what `copyWith`'s parameters default to,
/// which its body compares them with, annotations, and the method of the
/// copy class `NCopyWith` beside the getters it names after fields.
const freezedFields = {'freezed', 'pragma', 'call', 'useResult'};

/// The names dart_mappable's code declares beside a type `N`.
const mappableSuffixes = ['Mapper', 'Mappable', 'CopyWith', 'ValueCopy'];

/// The type names dart_mappable's code and the dart_mappable models read
/// from their imports.
const mappableTypes = {
  'MappableClass', 'GenerateMethods', 'ClassMapperBase', 'MapperContainer', //
  'Field', 'MappableFields', 'DecodingData', 'ObjectCopyWith',
  'ClassCopyWith', 'ClassCopyWithBase', 'ListCopyWith', 'MapCopyWith',
  'CopyWithData', 'FieldCopyWithData', 'Then',
};

/// The names of the members dart_mappable's copy class `NCopyWith` has
/// beside the getters it names after fields.
const mappableFields = {'call'};

/// Hands out unique names in one namespace.
final class NameAllocator {
  /// Creates an allocator with [taken] names already used, where a name `N`
  /// it hands out takes `N` with each of [suffixes] too.
  NameAllocator([Iterable<String> taken = const [], this.suffixes = const []])
    : _taken = {...taken};

  final Set<String> _taken;

  /// What a name it hands out takes with it, appended.
  final List<String> suffixes;

  /// Whether [name] and the names that go with it are free.
  bool _free(String name) =>
      !_taken.contains(name) &&
      suffixes.every((s) => !_taken.contains('$name$s'));

  /// Takes [name] if it is free, with the names that go with it; returns
  /// whether it was.
  bool claim(String name) {
    if (!_free(name)) return false;
    _taken.add(name);
    for (final s in suffixes) {
      _taken.add('$name$s');
    }
    return true;
  }

  /// Gives back [name], which [claim] took, with the names that went with
  /// it.
  void release(String name) {
    _taken.remove(name);
    for (final s in suffixes) {
      _taken.remove('$name$s');
    }
  }

  /// [base] if it is free, else [base] with the smallest number from 2 that
  /// makes it free.
  String allocate(String base) {
    if (claim(base)) return base;
    var n = 2;
    while (!claim('$base$n')) {
      n++;
    }
    return '$base$n';
  }

  /// Names for [bases] in order: every free one first, then the others
  /// numbered. So `User2` keeps its name even after `user` and `User`.
  List<String> allocateAll(List<String> bases) {
    final names = <String?>[
      for (final base in bases) claim(base) ? base : null,
    ];
    return [
      for (var i = 0; i < bases.length; i++) names[i] ?? allocate(bases[i]),
    ];
  }
}

/// A member name for [raw] that is no reserved word or member, made unique
/// by [names].
String memberName(
  String raw,
  NameAllocator names, {
  Set<String> reserved = reservedMembers,
}) {
  var name = camelCase(raw);
  if (reservedWords.contains(name) || reserved.contains(name)) {
    name = '$name\$';
  }
  return names.allocate(name);
}
