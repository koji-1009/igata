/// The keywords of a schema by what they ask of: nothing, a kind of value,
/// the parts of one; and which a version of the Schema Object has.
library;

import '../loader/document.dart';

/// Whether [k] is an `if` without `then` and `else`, or a `then` or `else`
/// without `if`, in the schema [m]: it asks nothing. An `if` evaluates
/// for an `unevaluatedProperties` or `unevaluatedItems` beside it, which
/// it asks something of then.
bool lone(Map<String, Object?> m, String k) => switch (k) {
  'if' =>
    !m.containsKey('then') &&
        !m.containsKey('else') &&
        !m.containsKey('unevaluatedProperties') &&
        !m.containsKey('unevaluatedItems'),
  'then' || 'else' => !m.containsKey('if'),
  _ => false,
};

/// Whether key [k] of a schema of [version] says something of the values it
/// admits: a keyword that asks something of a value ([_asking]), but in 3.0
/// one a 3.0 Schema Object does not define ([_notIn30]), and in 3.1 and 3.2
/// 3.0's `nullable`. Any other says nothing, one igata does not know too:
/// an annotation (`title`, `x-…`), an identifier (`$id`), a view
/// (`readOnly`), what content is, `discriminator`.
bool saysOfValues(OasVersion version, String k) =>
    _asking.contains(k) &&
    (version.isJsonSchema ? k != 'nullable' : !_notIn30.contains(k));

/// Whether key [k] of a schema says nothing of the values it admits in any
/// version ([saysOfValues]), or is 3.0's `nullable`, which says nothing
/// without `type`.
bool isAnnotation(String k) => k == 'nullable' || !_asking.contains(k);

/// The keywords that ask something of a value.
const _asking = {
  'type',
  'nullable',
  'enum',
  'const',
  r'$ref',
  r'$dynamicRef',
  'allOf',
  'anyOf',
  'oneOf',
  'not',
  'if',
  'then',
  'else',
  ...valueKeywords,
  ...objectKeywords,
  ...arrayKeywords,
};

/// Those of [_asking] that a 3.0 Schema Object does not define.
const _notIn30 = {
  'const',
  r'$dynamicRef',
  'if',
  'then',
  'else',
  'dependentRequired',
  'dependentSchemas',
  'patternProperties',
  'unevaluatedProperties',
  'propertyNames',
  'prefixItems',
  'unevaluatedItems',
  'contains',
  'minContains',
  'maxContains',
};

/// The keywords that apply schemas to an object's keys or values or to an
/// array's items, which `Acceptance.acceptsAt` reads.
const partKeywords = {
  'properties',
  'patternProperties',
  'additionalProperties',
  'propertyNames',
  'dependentSchemas',
  'prefixItems',
  'items',
  'contains',
  'unevaluatedProperties',
  'unevaluatedItems',
};

/// The keywords on strings only.
const stringKeywords = {'pattern', 'minLength', 'maxLength'};

/// The keywords on numbers only.
const numberKeywords = {
  'minimum',
  'maximum',
  'exclusiveMinimum',
  'exclusiveMaximum',
  'multipleOf',
};

/// The keywords on strings and on numbers.
const valueKeywords = {...stringKeywords, ...numberKeywords};

/// The keywords on objects only: values of other kinds pass them.
const objectKeywords = {
  'required',
  'dependentRequired',
  'minProperties',
  'maxProperties',
  'dependentSchemas',
  'properties',
  'patternProperties',
  'additionalProperties',
  'unevaluatedProperties',
  'propertyNames',
};

/// The keywords on arrays only: values of other kinds pass them.
const arrayKeywords = {
  'minItems',
  'maxItems',
  'minContains',
  'maxContains',
  'uniqueItems',
  'items',
  'prefixItems',
  'unevaluatedItems',
  'contains',
};
