/// What a schema's keywords are, read from the schema object alone: which
/// say nothing of the values, which ask of objects, arrays, strings or
/// numbers, what they document, and the dialect `$schema` names.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../patterns.dart';
import '../refutation.dart';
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

/// Whether keyword [k] says nothing of the values a schema admits.
bool isAnnotation(String k) => _annotations.contains(k) || k.startsWith('x-');

/// Whether keyword [k] is an annotation in kanagata's narrow sense: one
/// that neither identifies a schema nor chooses a view.
bool isPlainAnnotation(String k) =>
    _plainAnnotations.contains(k) || k.startsWith('x-');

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

/// The keys of the properties the schema [part] says something of, where
/// it says only what no Dart type says ([untypedKeywords]) of the value and
/// of its properties, and anything of keys no value has ([absent]) or of
/// kinds no value is (values of [kinds] only), which asks nothing; `null`
/// where it says more.
Set<String>? boundsOnly(Node part, int kinds, bool Function(String) absent) {
  if (part.value == true) return const {};
  final m = part.map;
  if (m == null) return null;
  bool untyped(String k) => untypedKeywords.contains(k) || k.startsWith('x-');
  final keys = <String>{};
  for (final MapEntry(:key, :value) in m.entries) {
    if (untyped(key) ||
        (kinds & Kind.object == 0 && objectKeywords.contains(key)) ||
        (kinds & Kind.array == 0 && arrayKeywords.contains(key))) {
      continue;
    }
    if (key != 'properties' || value is! Map<String, Object?>) return null;
    for (final MapEntry(key: k, value: s) in value.entries) {
      if (absent(k)) continue;
      if (s != true && (s is! Map<String, Object?> || !s.keys.every(untyped))) {
        return null;
      }
      keys.add(k);
    }
  }
  return keys;
}

const _plainAnnotations = {
  'title',
  'description',
  r'$comment',
  'default',
  'example',
  'examples',
  'deprecated',
  'externalDocs',
  'xml',
  'format',
};

/// Keywords that say nothing of the values a schema admits.
const _annotations = {
  'title',
  'description',
  'default',
  'example',
  'examples',
  'deprecated',
  'readOnly',
  'writeOnly',
  'format',
  r'$comment',
  r'$id',
  r'$anchor',
  r'$dynamicAnchor',
  r'$schema',
  r'$defs',
  'definitions',
  'externalDocs',
  'xml',
  'discriminator',
  'contentEncoding',
  'contentMediaType',
  'contentSchema',
  'nullable',
};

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
/// too, though not one of one kind (kanagata's `makes: member`).
const objectMemberKeywords = [
  'dependentRequired',
  'dependentSchemas',
  'propertyNames',
];

/// The keywords of strings.
const stringKeywords = ['pattern', 'minLength', 'maxLength'];

/// The keywords of numbers.
const numberKeywords = [
  'minimum',
  'maximum',
  'exclusiveMinimum',
  'exclusiveMaximum',
  'multipleOf',
];

/// The keywords that say a schema's kinds, or reach other schemas.
const kindKeywords = {'type', r'$ref', r'$dynamicRef', 'nullable'};

/// Keywords no Dart type says: bounds, lengths, patterns and annotations.
const untypedKeywords = {
  'minLength', 'maxLength', 'pattern', 'minimum', 'maximum', //
  'exclusiveMinimum', 'exclusiveMaximum', 'multipleOf', 'title',
  'description', r'$comment', 'examples', 'example', 'default', 'deprecated',
};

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
