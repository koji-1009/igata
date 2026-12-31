// Which values a schema admits, and which it lists, as JSON Schema 2020-12
// (3.1, 3.2) and the 3.0 Schema Object define them.
import 'package:igata/src/diagnostics.dart';
import 'package:igata/src/ir/refutation/acceptance.dart';
import 'package:igata/src/ir/refutation/listing.dart';
import 'package:igata/src/ir/refutation/schema_keywords.dart';
import 'package:igata/src/ir/semantics_ir.dart';
import 'package:igata/src/loader/document.dart';
import 'package:igata/src/loader/json_parser.dart';
import 'package:test/test.dart';

/// The schema [keywordsOf] reads.
Node schemaIn(SchemaKeywords keywords) =>
    keywords.document.root.child('components').child('schemas').child('X');

/// Which keywords apply in a document of [version] with the schema [schema]
/// (JSON) beside `Word` (a string), `Flag` (a boolean) and `Named` (an
/// object with a `name`).
SchemaKeywords keywordsOf(String schema, {String version = '3.1.0'}) =>
    SchemaKeywords(
      Document.parse(
        '{"openapi": "$version", "components": {"schemas": {'
        '"Word": {"type": "string"}, "Flag": {"type": "boolean"}, '
        '"Named": {"type": "object", "required": ["name"]}, "X": $schema}}}',
        DocumentSource(url: Uri.parse('file:///api/openapi.json')),
        Diagnostics(),
      ),
    );

/// A `pattern` Dart cannot read, so that no string can be decided by it.
const unread = '{"pattern": "(?<"}';

void main() {
  group('a schema admits', () {
    /// Whether [schema] admits the JSON value [value].
    bool? admits(
      String schema,
      String value, {
      String version = '3.1.0',
      bool loose = false,
    }) {
      final keywords = keywordsOf(schema, version: version);
      return Acceptance(
        keywords,
        looseNullable: loose,
      ).acceptsAt(schemaIn(keywords), parseJson(value));
    }

    /// Checks that [schema] admits each of [yes] and rejects each of [no],
    /// and decides none of [unknown].
    void check(
      String schema, {
      List<String> yes = const [],
      List<String> no = const [],
      List<String> unknown = const [],
      String version = '3.1.0',
      bool loose = false,
    }) {
      for (final (values, expected) in [
        (yes, true),
        (no, false),
        (unknown, null),
      ]) {
        for (final value in values) {
          expect(
            admits(schema, value, version: version, loose: loose),
            expected,
            reason: '$schema of $value in $version',
          );
        }
      }
    }

    test('every value, or none', () {
      check('true', yes: ['1', 'null', '{}']);
      check('{}', yes: ['1', 'null', '{}']);
      check('false', no: ['1', 'null', '{}']);
    });

    test('values by type', () {
      check('{"type": "string"}', yes: ['"a"'], no: ['1', 'null', '[]']);
      check('{"type": ["string", "null"]}', yes: ['"a"', 'null'], no: ['1']);
      check('{"type": "integer"}', yes: ['1', '1.0'], no: ['1.5', '"1"']);
      check('{"type": "number"}', yes: ['1', '1.5'], no: ['true']);
    });

    test('values listed, compared by value', () {
      check('{"const": 1}', yes: ['1', '1.0'], no: ['2', 'true', '"1"']);
      check(
        '{"const": {"a": 1, "b": [2]}}',
        yes: ['{"b": [2], "a": 1}'],
        no: ['{"a": 1}', '{"a": 1, "b": [2], "c": 3}', '{"a": 1, "c": [2]}'],
      );
      check(
        '{"enum": [null, [1, 2], 1e400]}',
        yes: ['null', '[1, 2]', '10e399'],
        no: ['0', '[2, 1]', '[1]', '1e401', '{}'],
      );
    });

    test('numbers between bounds, and multiples', () {
      check(
        '{"minimum": 1, "maximum": 3}',
        yes: ['1', '3', '"a"'],
        no: ['0.9', '3.1'],
      );
      check('{"exclusiveMinimum": 1}', yes: ['1.1'], no: ['1', '0']);
      check('{"exclusiveMaximum": 3}', yes: ['2.9'], no: ['3', '4']);
      check('{"minimum": 1, "exclusiveMinimum": 1}', yes: ['2'], no: ['1']);
      check('{"minimum": 2, "exclusiveMinimum": 1}', yes: ['2'], no: ['1.5']);
      check('{"maximum": 2, "exclusiveMaximum": 3}', yes: ['2'], no: ['2.5']);
      check('{"maximum": 1e21}', yes: ['1e21', '1'], no: ['1.1e21']);
      check('{"minimum": 1e-7}', yes: ['1e-7', '1'], no: ['1e-8']);
      check(
        '{"multipleOf": 0.5}',
        yes: ['2', '1.5', '0', '-0.5', 'null'],
        no: ['0.75', '0.1'],
      );
    });

    test('strings by length and pattern', () {
      check('{"minLength": 2}', yes: ['"ab"', '1'], no: ['"a"', '"😀"']);
      check('{"maxLength": 1}', yes: ['"😀"', '""'], no: ['"ab"']);
      check('{"pattern": "^a"}', yes: ['"ab"', '1'], no: ['"ba"']);
      check(unread, yes: ['1'], unknown: ['"a"']);
    });

    test('objects by their keys', () {
      check('{"required": ["a"]}', yes: ['{"a": null}', '1'], no: ['{}']);
      check('{"minProperties": 1}', yes: ['{"a": 1}', '[]'], no: ['{}']);
      check(
        '{"maxProperties": 1}',
        yes: ['{}', '{"a": 1}'],
        no: ['{"a": 1, "b": 2}'],
      );
      check(
        '{"dependentRequired": {"a": ["b", "c"]}}',
        yes: ['{}', '{"b": 1}', '{"a": 1, "b": 2, "c": 3}'],
        no: ['{"a": 1}', '{"a": 1, "b": 2}'],
      );
      check(
        '{"propertyNames": {"maxLength": 1}}',
        yes: ['{}', '{"a": 1}', '"ab"'],
        no: ['{"a": 1, "ab": 2}'],
      );
      check(
        '{"dependentSchemas": {"a": {"required": ["b"]}}}',
        yes: ['{}', '{"c": 1}', '{"a": 1, "b": 2}', '"a"'],
        no: ['{"a": 1}'],
      );
    });

    test('objects by the values of their keys', () {
      check(
        '{"properties": {"a": {"type": "string"}}}',
        yes: ['{}', '{"a": "x"}', '{"b": 1}', '1'],
        no: ['{"a": 1}'],
      );
      check(
        '{"patternProperties": {"^a": {"type": "string"}}}',
        yes: ['{"ab": "x"}', '{"b": 1}', '[1]'],
        no: ['{"ab": 1}', '{"b": 1, "a": 2}'],
      );
      check(
        '{"patternProperties": {"(?<": {"type": "string"}}}',
        yes: ['{}'],
        unknown: ['{"a": "x"}'],
      );
      check(
        '{"properties": {"a": true}, "patternProperties": {"^x-": true}, '
        '"additionalProperties": {"type": "string"}}',
        yes: ['{"a": 1, "x-b": 2, "c": "d"}', '1'],
        no: ['{"c": 1}'],
      );
    });

    test('arrays by their length and items', () {
      check('{"minItems": 1}', yes: ['[1]', '{}'], no: ['[]']);
      check('{"maxItems": 1}', yes: ['[]', '[1]'], no: ['[1, 2]']);
      check(
        '{"uniqueItems": true}',
        yes: ['[]', '[1, 2, "1"]', '"aa"'],
        no: ['[1, 2, 1.0]', '[{"a": 1}, {"a": 1}]'],
      );
      check('{"uniqueItems": false}', yes: ['[1, 1]']);
      check(
        '{"items": {"type": "string"}}',
        yes: ['[]', '["a", "b"]', '1'],
        no: ['["a", 1]'],
      );
      check(
        '{"prefixItems": [{"type": "string"}, {"type": "integer"}]}',
        yes: ['[]', '["a"]', '["a", 1, null]', '1'],
        no: ['[1]', '["a", "b"]'],
      );
      check(
        '{"prefixItems": [{"type": "string"}], "items": {"type": "integer"}}',
        yes: ['["a", 1]'],
        no: ['["a", 1, "b"]', '[1]'],
      );
    });

    test('arrays by the items that match contains', () {
      check(
        '{"contains": {"type": "string"}}',
        yes: ['["a"]', '[1, "a"]', '{}'],
        no: ['[]', '[1]'],
      );
      check(
        '{"contains": {"type": "string"}, "minContains": 2, "maxContains": 3}',
        yes: ['["a", "b"]', '["a", "b", "c", 1]'],
        no: ['["a", 1]', '["a", "b", "c", "d"]'],
      );
      check(
        '{"contains": {"type": "string"}, "minContains": 0}',
        yes: ['[]', '[1]'],
      );
      check('{"minContains": 2, "maxContains": 3}', yes: ['[]', '[1]']);
      check('{"contains": $unread}', yes: ['[1]'], unknown: ['["a"]']);
    });

    test('values by schemas met', () {
      check(
        '{"allOf": [{"minimum": 1}, {"maximum": 3}]}',
        yes: ['1', '3'],
        no: ['0', '4'],
      );
      check(
        '{"anyOf": [{"type": "string"}, {"minimum": 1}]}',
        yes: ['"a"', '1', 'null'],
        no: ['0'],
      );
      check(
        '{"oneOf": [{"minimum": 1}, {"maximum": 3}, {"type": "string"}]}',
        yes: ['0', '4'],
        no: ['2', '"a"'],
      );
      check('{"oneOf": [{"type": "string"}, {"type": "null"}]}', no: ['1']);
    });

    test('values a not leaves', () {
      check('{"not": {"type": "string"}}', yes: ['1'], no: ['"a"']);
      check('{"not": true}', no: ['1']);
      check('{"not": false}', yes: ['1']);
    });

    test('values by an if, a then and an else', () {
      const integers = '"if": {"type": "integer"}';
      check(
        '{$integers, "then": {"minimum": 1}, "else": {"type": "string"}}',
        yes: ['1', '"a"'],
        no: ['0', 'null'],
      );
      check('{$integers, "then": {"minimum": 1}}', yes: ['null'], no: ['0']);
      check('{$integers, "else": {"type": "null"}}', yes: ['0'], no: ['"a"']);
      check('{$integers}', yes: ['1', '"a"']);
      check('{"then": false, "else": false}', yes: ['1']);
    });

    test('values a reference and what is beside it admit', () {
      const beside = r'{"$ref": "#/components/schemas/Word", "minLength": 2}';
      check(beside, yes: ['"ab"'], no: ['"a"', '1']);
      // 3.0 ignores what is beside a $ref.
      check(beside, version: '3.0.3', yes: ['"ab"', '"a"'], no: ['1']);
    });

    test('annotations and extensions ask nothing', () {
      check(
        '{"title": "a", "format": "date", "readOnly": true, "x-type": "b"}',
        yes: ['1', '"a"'],
      );
    });

    test('what one part cannot decide, the others may', () {
      check('{"allOf": [$unread, {"maxLength": 1}]}', no: ['"ab"']);
      check('{"allOf": [$unread, {"maxLength": 1}]}', unknown: ['"a"']);
      check('{"anyOf": [$unread, {"maxLength": 1}]}', yes: ['"a"']);
      check('{"anyOf": [$unread, {"maxLength": 1}]}', unknown: ['"ab"']);
      check(
        '{"oneOf": [$unread, {"maxLength": 1}, {"minLength": 1}]}',
        no: ['"a"'],
        unknown: ['"ab"'],
      );
      check('{"not": $unread}', unknown: ['"a"'], no: ['1']);
      check('{"if": $unread, "then": false}', unknown: ['"a"'], no: ['1']);
      check(
        '{"properties": {"a": $unread, "b": {"type": "string"}}}',
        no: ['{"a": "x", "b": 1}'],
        unknown: ['{"a": "x", "b": "y"}'],
      );
    });

    test('null by the nullable of 3.0', () {
      void check30(
        String schema, {
        List<String> yes = const [],
        List<String> no = const [],
        bool loose = false,
      }) => check(schema, yes: yes, no: no, loose: loose, version: '3.0.3');
      // Beside type alone, as OpenAPI 3.0.3 clarifies it.
      check30(
        '{"type": "string", "nullable": true}',
        yes: ['null', '"a"'],
        no: ['1'],
      );
      check30('{"type": "string", "nullable": false}', no: ['null']);
      check30('{"enum": ["a"], "nullable": true}', yes: ['"a"'], no: ['null']);
      check30(
        '{"type": "string", "enum": ["a"], "nullable": true}',
        no: ['null'],
      );
      // Anywhere, read loosely.
      check30(
        '{"enum": ["a"], "nullable": true}',
        loose: true,
        yes: ['"a"', 'null'],
        no: ['"b"'],
      );
      check30(
        '{"allOf": [{"type": "string"}], "nullable": true}',
        loose: true,
        yes: ['null'],
        no: ['1'],
      );
      check30('{"enum": ["a"], "nullable": false}', loose: true, no: ['null']);
      // 3.1 has no such keyword.
      check('{"type": "string", "nullable": true}', no: ['null'], loose: true);
    });

    test('keywords 3.0 does not have ask nothing in it', () {
      check('{"const": 1}', version: '3.0.3', yes: ['2']);
      check(
        '{"prefixItems": [{"type": "string"}], "items": {"type": "integer"}}',
        version: '3.0.3',
        yes: ['[1]'],
        no: ['["a"]'],
      );
      check(
        '{"minimum": 1, "exclusiveMinimum": true}',
        version: '3.0.3',
        yes: ['2'],
        no: ['1'],
      );
    });
  });

  test('the values the not of a schema lists', () {
    for (final (version, schema, values) in [
      ('3.1.0', '{"not": {"const": "a"}}', ['a']),
      ('3.1.0', '{"not": {"enum": ["a", 1]}}', ['a', 1]),
      ('3.1.0', '{"not": {"enum": ["a", 1], "type": "string"}}', ['a']),
      ('3.1.0', '{"not": {"enum": ["a", "bb"], "minLength": 2}}', ['bb']),
      ('3.1.0', '{"not": {"not": {"not": {"const": "a"}}}}', ['a']),
      ('3.1.0', '{"not": {"not": {"const": "a"}}}', null),
      (
        '3.1.0',
        '{"not": {"not": {"not": {"const": "a"}, "type": "string"}}}',
        null,
      ),
      ('3.1.0', '{"not": {"minLength": 1}}', null),
      ('3.1.0', '{"not": {"enum": ["a"], "pattern": "(?<"}}', null),
      ('3.0.3', '{"not": {"enum": ["a"]}}', ['a']),
      ('3.0.3', '{"not": {"const": "a"}}', null),
    ]) {
      final keywords = keywordsOf(schema, version: version);
      final found = Acceptance(
        keywords,
        looseNullable: false,
      ).notValues(schemaIn(keywords));
      expect(
        found == null ? null : [for (final (value, _) in found) value],
        values,
        reason: '$schema in $version',
      );
    }
  });

  test('the values a schema lists', () {
    for (final (version, loose, schema, values) in [
      ('3.1.0', false, '{"const": "a"}', ['a']),
      ('3.1.0', false, '{"enum": ["a", 1]}', ['a', 1]),
      ('3.1.0', false, '{"type": "boolean"}', [true, false]),
      ('3.1.0', false, '{"type": ["boolean", "null"]}', [true, false, null]),
      ('3.1.0', false, '{"type": "null"}', [null]),
      ('3.1.0', false, '{"type": ["boolean", "string"]}', null),
      ('3.1.0', false, 'true', null),
      ('3.1.0', false, r'{"$ref": "#/components/schemas/Flag"}', [true, false]),
      (
        '3.1.0',
        false,
        r'{"$ref": "#/components/schemas/Word", "enum": ["a"]}',
        ['a'],
      ),
      (
        '3.0.3',
        false,
        r'{"$ref": "#/components/schemas/Word", "enum": ["a"]}',
        null,
      ),
      (
        '3.1.0',
        false,
        '{"oneOf": [{"const": "a"}, {"enum": ["b", "c"]}]}',
        ['a', 'b', 'c'],
      ),
      (
        '3.1.0',
        false,
        '{"anyOf": [{"const": "a"}, {"type": "null"}]}',
        ['a', null],
      ),
      ('3.1.0', false, '{"anyOf": [{"const": "a"}, {"type": "string"}]}', null),
      // 3.0's nullable adds null beside a type without enum, or anywhere read
      // loosely.
      (
        '3.0.3',
        false,
        '{"type": "boolean", "nullable": true}',
        [true, false, null],
      ),
      ('3.0.3', false, '{"type": "boolean", "nullable": false}', [true, false]),
      (
        '3.0.3',
        false,
        '{"type": "string", "enum": ["a"], "nullable": true}',
        ['a'],
      ),
      ('3.0.3', false, '{"enum": ["a"], "nullable": true}', ['a']),
      ('3.0.3', true, '{"enum": ["a"], "nullable": true}', ['a', null]),
      ('3.0.3', true, '{"enum": ["a", null], "nullable": true}', ['a', null]),
      (
        '3.0.3',
        false,
        r'{"$ref": "#/components/schemas/Flag", "type": "boolean", '
            '"nullable": true}',
        [true, false],
      ),
      ('3.1.0', false, '{"type": "boolean", "nullable": true}', [true, false]),
    ]) {
      final keywords = keywordsOf(schema, version: version);
      expect(
        Listing(keywords, looseNullable: loose).listed(schemaIn(keywords)),
        values,
        reason: '$schema in $version${loose ? ', loosely' : ''}',
      );
    }
  });

  test('the kinds of value a schema admits at most', () {
    for (final (schema, kinds) in [
      ('true', Kind.all),
      ('false', 0),
      ('{}', Kind.all),
      ('{"type": "string"}', Kind.string),
      ('{"type": ["object", "null"]}', Kind.object | Kind.nul),
      ('{"const": "a"}', Kind.string),
      ('{"const": 1, "type": "number"}', Kind.integer),
      ('{"enum": ["a", 1.5, null]}', Kind.string | Kind.fraction | Kind.nul),
      (r'{"$ref": "#/components/schemas/Named"}', Kind.object),
      (
        '{"allOf": [{"type": ["string", "array"]}, {"type": ["array", "null"]}]}',
        Kind.array,
      ),
      (
        '{"anyOf": [{"type": "string"}, {"type": "null"}]}',
        Kind.string | Kind.nul,
      ),
      (
        '{"oneOf": [{"type": "string"}, {"type": "null"}], '
            '"type": ["null", "array"]}',
        Kind.nul,
      ),
    ]) {
      final keywords = keywordsOf(schema);
      expect(
        Listing(keywords, looseNullable: false).kindsAtMost(schemaIn(keywords)),
        kinds,
        reason: schema,
      );
    }
  });

  test('whether a schema admits every value of a kind', () {
    for (final (version, schema, every, notEvery) in [
      ('3.1.0', '{}', [Kind.string, Kind.object, Kind.number], <int>[]),
      ('3.1.0', '{"type": "string"}', [Kind.string], [Kind.object]),
      ('3.1.0', '{"type": "integer"}', <int>[], [Kind.number]),
      ('3.1.0', '{"minLength": 1}', [Kind.number, Kind.object], [Kind.string]),
      ('3.1.0', '{"minimum": 1}', [Kind.string, Kind.array], [Kind.number]),
      ('3.1.0', '{"required": ["a"]}', [Kind.string], [Kind.object]),
      ('3.1.0', '{"minItems": 1}', [Kind.object], [Kind.array]),
      ('3.1.0', '{"const": "a"}', <int>[], [Kind.string, Kind.object]),
      (
        '3.1.0',
        '{"allOf": [{"type": ["string", "array"]}, {"minLength": 1}]}',
        [Kind.array],
        [Kind.string, Kind.object],
      ),
      (
        '3.1.0',
        '{"anyOf": [{"minLength": 1}, {"type": "string"}]}',
        [Kind.string, Kind.object],
        <int>[],
      ),
      (
        '3.1.0',
        '{"anyOf": [{"type": "array"}, {"type": "object"}]}',
        [Kind.array, Kind.object],
        [Kind.string],
      ),
      (
        '3.1.0',
        r'{"$ref": "#/components/schemas/Named"}',
        <int>[],
        [Kind.object, Kind.string],
      ),
      (
        '3.1.0',
        r'{"$ref": "#/components/schemas/Word", "minLength": 1}',
        <int>[],
        [Kind.string],
      ),
      (
        '3.0.3',
        r'{"$ref": "#/components/schemas/Word", "minLength": 1}',
        [Kind.string],
        [Kind.object],
      ),
      (
        '3.0.3',
        '{"type": "string", "nullable": true}',
        [Kind.string],
        [Kind.object],
      ),
    ]) {
      final keywords = keywordsOf(schema, version: version);
      final listing = Listing(keywords, looseNullable: false);
      final node = schemaIn(keywords);
      for (final (kinds, expected) in [(every, true), (notEvery, false)]) {
        for (final kind in kinds) {
          expect(
            listing.admitsEveryOf(node, kind),
            expected,
            reason: '$schema of kind $kind in $version',
          );
        }
      }
    }
  });
}
