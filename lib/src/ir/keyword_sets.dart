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

/// Whether a Schema Object of [version] has keyword [k]: in 3.0, one it
/// does not define is no keyword, which says nothing (kanagata's
/// `NOT_IN_30`).
bool defines(OasVersion version, String k) =>
    version.isJsonSchema || !notIn30Keywords.contains(k);

/// The keywords that say nothing of the values a schema admits:
/// annotations, identifiers, views, what content is, `discriminator`.
const silentKeywords = {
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
  'readOnly',
  'writeOnly',
  r'$id',
  r'$anchor',
  r'$dynamicAnchor',
  r'$schema',
  r'$defs',
  'definitions',
  'discriminator',
  'contentEncoding',
  'contentMediaType',
  'contentSchema',
};

/// The keywords igata reads that a 3.0 Schema Object does not define: in a
/// 3.0 document they say nothing.
const notIn30Keywords = {
  'const',
  'dependentRequired',
  'minContains',
  'maxContains',
  r'$dynamicRef',
  'if',
  'then',
  'else',
  'dependentSchemas',
  'patternProperties',
  'unevaluatedProperties',
  'propertyNames',
  'prefixItems',
  'unevaluatedItems',
  'contains',
  r'$id',
  r'$anchor',
  r'$dynamicAnchor',
  r'$schema',
  r'$defs',
  'definitions',
  'contentMediaType',
  'contentEncoding',
  'contentSchema',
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
