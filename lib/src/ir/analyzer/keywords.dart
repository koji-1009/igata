/// What a schema's keywords are, read from the schema object alone: which
/// say nothing of the values, which the facets read, what they document,
/// and the dialect `$schema` names. The tables of keywords by the kind of
/// value they ask of are `keyword_sets.dart`.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../keyword_sets.dart';
import '../patterns.dart';
import '../semantics_ir.dart';
import '../values.dart';

/// Accepts a `$schema` or `jsonSchemaDialect` that names the dialect igata
/// reads: JSON Schema 2020-12, or the OAS dialect built on it. Another
/// dialect's keywords mean other things (draft-07's array `items`), so it is
/// an error.
void readDialect(String at, Object? id) {
  final text = '$id';
  if (text.startsWith('https://spec.openapis.org/oas/3.1/dialect/') ||
      text.startsWith('https://spec.openapis.org/oas/3.2/dialect/') ||
      text.replaceFirst(RegExp(r'#$'), '') ==
          'https://json-schema.org/draft/2020-12/schema') {
    return;
  }
  throw GenerateError(
    at,
    '${id is String ? '"$id"' : text} is a dialect igata does not read: it '
    'reads JSON Schema 2020-12, the OAS dialect',
  );
}

/// Whether the schema [m] says nothing of the values: annotations alone.
bool isEmptySchema(Map<String, Object?> m) => m.keys.every(isAnnotation);

/// Whether [schema], an `unevaluatedProperties` or `unevaluatedItems`,
/// asks something of what is left to it: `false`, or a schema that does
/// not admit every value.
bool asksOfRest(Object? schema) =>
    schema == false ||
    (schema is Map<String, Object?> && !isEmptySchema(schema));

/// Whether a `propertyNames` asks anything of keys in [version]: every key
/// is a string already.
bool asksOfNames(Object? names, OasVersion version) {
  if (!version.isJsonSchema || names == null || names == true) return false;
  if (names is! Map<String, Object?>) return names == false;
  return names.keys.any(
    (k) => !isAnnotation(k) && !(k == 'type' && names['type'] == 'string'),
  );
}

/// The keywords of objects the object facet reads in [version].
List<String> objectAsking(OasVersion version) =>
    version.isJsonSchema ? _objectAsking31 : _objectAsking30;

/// The keywords of arrays the array facet reads in [version].
List<String> arrayAsking(OasVersion version) =>
    version.isJsonSchema ? _arrayAsking31 : _arrayAsking30;

/// The values the keywords of a schema of strings alone, or of numbers
/// alone, fix ([m], of the [kinds] its `type` says), where it lists none:
/// `""` where `maxLength` is 0, or else the texts of a `pattern` of fixed
/// text ([fixedTexts]); the one number its bounds and `multipleOf` admit
/// ([onlyNumber]). With `null` where it admits `null`; each where [node]
/// is. `null` where they fix none.
List<(Object?, Node)>? fixedValues(
  Node node,
  Map<String, Object?> m,
  int kinds,
  OasVersion version,
) {
  final values = switch (kinds & ~Kind.nul) {
    Kind.string when countOf(m['maxLength']) == 0 => [''],
    Kind.string => switch (m['pattern']) {
      final String pattern => fixedTexts(pattern),
      _ => null,
    },
    Kind.integer || Kind.number => switch (onlyNumber(
      m,
      version,
      integers: kinds & Kind.fraction == 0,
    )) {
      final number? => [number],
      null => null,
    },
    _ => null,
  };
  if (values == null) return null;
  return [
    for (final v in values) (v, node),
    if (kinds & Kind.nul != 0) (null, node),
  ];
}

/// What the schema [m] documents: its title, description, default and the
/// value constraints it states ([constraintsOf]).
Doc docOf(Map<String, Object?> m, OasVersion version) {
  final title = m['title'];
  final description = m['description'];
  return Doc(
    title: title is String ? title : null,
    description: description is String ? description : null,
    deprecated: m['deprecated'] == true,
    hasDefault: m.containsKey('default'),
    defaultValue: m['default'],
    constraints: constraintsOf(m, version),
  );
}

/// The value constraints [m] states as JSON Schema defines them
/// ([Doc.constraints]), of numbers a Dart number holds: in 3.0, `minimum`
/// beside `exclusiveMinimum: true` is `exclusiveMinimum` (and `maximum`
/// beside `exclusiveMaximum: true` `exclusiveMaximum`).
Map<String, Object?> constraintsOf(Map<String, Object?> m, OasVersion version) {
  bool isNumber(Object? n) => n is int || (n is double && n.isFinite);
  final constraints = <String, Object?>{};
  for (final (inclusive, exclusive) in const [
    ('minimum', 'exclusiveMinimum'),
    ('maximum', 'exclusiveMaximum'),
  ]) {
    final bound = m[inclusive];
    final open = m[exclusive];
    if (!version.isJsonSchema) {
      if (isNumber(bound)) {
        constraints[open == true ? exclusive : inclusive] = bound;
      }
      continue;
    }
    if (isNumber(bound)) constraints[inclusive] = bound;
    if (isNumber(open)) constraints[exclusive] = open;
  }
  final step = m['multipleOf'];
  if (isNumber(step) && (step as num) > 0) constraints['multipleOf'] = [step];
  for (final key in const [
    'minLength',
    'maxLength',
    'pattern',
    'minItems',
    'maxItems',
    'uniqueItems',
    'minProperties',
    'maxProperties',
  ]) {
    final value = m[key];
    if (switch (key) {
      'pattern' => value is String,
      'uniqueItems' => value == true,
      _ => countOf(value) != null,
    }) {
      constraints[key] = key == 'pattern' ? [value] : value;
    }
  }
  return constraints.isEmpty ? const {} : constraints;
}

/// Whether the schema [m] says that a string is bytes: by `format: binary`
/// in 3.0, and in 3.1, which says that `format` has no effect on how content
/// is encoded, where [binaryFormat] asks to read it as 3.0 does; and in 3.1
/// by `contentEncoding: binary` (MIME's, in any case), or a binary
/// `contentMediaType` that no other encoding makes text.
bool saysBytes(
  Map<String, Object?> m,
  OasVersion version, {
  required bool binaryFormat,
}) {
  if (!version.isJsonSchema) return m['format'] == 'binary';
  if (binaryFormat && m['format'] == 'binary') return true;
  final encoding = m['contentEncoding'];
  final mediaType = m['contentMediaType'];
  return encoding is String && encoding.toLowerCase() == 'binary' ||
      mediaType is String &&
          !m.containsKey('contentEncoding') &&
          isBinaryMediaType(mediaType);
}

/// Whether the schema [m] says that a number is a `double`.
bool saysDouble(Map<String, Object?> m) =>
    m['format'] == 'float' || m['format'] == 'double';

/// The keys of the properties the schema [part], of 3.1 or 3.2, says
/// something of, where it says only what no Dart type says (bounds, lengths,
/// patterns and the annotations but those that say the type of a value of
/// its kinds, or the views that have it) of the value and of its properties,
/// and anything of kinds no value is (values of [kinds] only, and at a key
/// of those [kindsAt] gives it, none where no value has it), which asks
/// nothing; `null` where it says more. [binaryFormat] is as [saysBytes]
/// reads it.
Set<String>? boundsOnly(
  Node part,
  int kinds,
  int Function(String key) kindsAt, {
  required bool binaryFormat,
}) {
  if (part.value == true) return const {};
  final m = part.map;
  if (m == null) return null;
  // Whether what [m] says is, of values of [kinds], a Dart type's.
  bool typing(Map<String, Object?> m, int kinds) =>
      m.containsKey('readOnly') ||
      m.containsKey('writeOnly') ||
      kinds & Kind.string != 0 &&
          saysBytes(m, OasVersion.v31, binaryFormat: binaryFormat) ||
      kinds & Kind.fraction != 0 && saysDouble(m);
  bool untyped(String key) => valueKeywords.contains(key) || isAnnotation(key);
  if (typing(m, kinds)) return null;
  final keys = <String>{};
  for (final MapEntry(:key, :value) in m.entries) {
    if (untyped(key) ||
        (kinds & Kind.object == 0 && objectKeywords.contains(key)) ||
        (kinds & Kind.array == 0 && arrayKeywords.contains(key))) {
      continue;
    }
    if (key != 'properties' || value is! Map<String, Object?>) return null;
    for (final MapEntry(key: k, value: s) in value.entries) {
      final kinds = kindsAt(k);
      if (kinds == 0) continue;
      if (s != true &&
          (s is! Map<String, Object?> ||
              typing(s, kinds) ||
              !s.keys.every(untyped))) {
        return null;
      }
      keys.add(k);
    }
  }
  return keys;
}

/// The keywords of objects that the object facet reads, in a 3.0 Schema
/// Object and in JSON Schema 2020-12 (3.1, 3.2).
const _objectAsking30 = [
  'properties',
  'required',
  'additionalProperties',
  'minProperties',
  'maxProperties',
];
const _objectAsking31 = [
  ..._objectAsking30,
  'patternProperties',
  'unevaluatedProperties',
  'propertyNames',
];

/// The keywords of arrays that the array facet reads.
const _arrayAsking30 = ['items', 'minItems', 'maxItems', 'uniqueItems'];
const _arrayAsking31 = [
  ..._arrayAsking30,
  'prefixItems',
  'contains',
  'unevaluatedItems',
];

/// The keywords of objects that make a schema of several kinds an object
/// too, though not one of one kind.
const objectMemberKeywords = [
  'dependentRequired',
  'dependentSchemas',
  'propertyNames',
];

/// The keywords that say a schema's kinds, or reach other schemas.
const kindKeywords = {'type', r'$ref', r'$dynamicRef', 'nullable'};

/// The keywords beside which `unevaluatedProperties` is not
/// `additionalProperties`: they evaluate properties too.
const evaluatingKeywords = [
  r'$ref',
  r'$dynamicRef',
  'allOf',
  'oneOf',
  'anyOf',
  'if',
  'dependentSchemas',
];

/// The keywords beside which `unevaluatedItems` is not `items`.
const evaluatingItemKeywords = [...evaluatingKeywords, 'contains'];
