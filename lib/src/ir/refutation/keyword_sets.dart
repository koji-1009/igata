/// The keywords of a schema by what they ask of: nothing, a kind of value,
/// the parts of one; and what a keyword that counts or names keys or items
/// says of a value.
library;

import '../semantics_ir.dart';
import '../values.dart';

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

/// Whether [x], an object or an array, passes keyword [k] of value [y]
/// where it counts or names its keys or items: `required`, `minProperties`,
/// `maxProperties`, `dependentRequired`, `minItems`, `maxItems`,
/// `uniqueItems`, `minContains` and `maxContains` (which `Refuter.acceptsAt`
/// counts with `contains`; without it they ask nothing); `null` for any
/// other keyword. A value that is not one JSON Schema defines asks
/// nothing.
bool? passesCounts(String k, Object? y, Object? x) {
  switch (k) {
    case 'required' when x is Map<String, Object?>:
      return y is! List<Object?> ||
          y.every((key) => key is! String || x.containsKey(key));
    case 'minProperties' when x is Map<String, Object?>:
      return x.length >= (countOf(y) ?? 0);
    case 'maxProperties' when x is Map<String, Object?>:
      final max = countOf(y);
      return max == null || x.length <= max;
    case 'dependentRequired' when x is Map<String, Object?>:
      return y is! Map<String, Object?> ||
          y.entries.every(
            (e) =>
                !x.containsKey(e.key) ||
                e.value is! List<Object?> ||
                (e.value as List<Object?>).every(
                  (n) => n is! String || x.containsKey(n),
                ),
          );
    case 'minItems' when x is List<Object?>:
      return x.length >= (countOf(y) ?? 0);
    case 'maxItems' when x is List<Object?>:
      final max = countOf(y);
      return max == null || x.length <= max;
    case 'uniqueItems' when x is List<Object?>:
      if (y != true) return true;
      for (var i = 0; i < x.length; i++) {
        for (var j = i + 1; j < x.length; j++) {
          if (jsonEquals(x[i], x[j])) return false;
        }
      }
      return true;
    case 'minContains' || 'maxContains' when x is List<Object?>:
      return true;
  }
  return null;
}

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
/// array's items, which `Refuter.acceptsAt` reads.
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

/// The keywords on strings and on numbers.
const valueKeywords = {
  'pattern',
  'minLength',
  'maxLength',
  'minimum',
  'maximum',
  'exclusiveMinimum',
  'exclusiveMaximum',
  'multipleOf',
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
