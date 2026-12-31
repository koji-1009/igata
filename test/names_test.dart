// The names the generated code keeps for itself, each as the rules of names
// list them (doc/type-rules.md#names).
import 'dart:convert';

import 'package:igata/igata.dart';
import 'package:igata/src/generate.dart';
import 'package:igata/src/ir/nominal_ir.dart';
import 'package:test/test.dart';

/// The words Dart reserves, and those doc/type-rules.md adds to them.
const words = [
  'assert', 'break', 'case', 'catch', 'class', 'const', 'continue', //
  'default', 'do', 'else', 'enum', 'extends', 'false', 'final', 'finally',
  'for', 'if', 'in', 'is', 'new', 'null', 'rethrow', 'return', 'super',
  'switch', 'this', 'throw', 'true', 'try', 'var', 'void', 'while', 'with',
  'dynamic', 'int', 'double', 'num', 'bool', 'await', 'yield',
];

void main() {
  /// The model of a document with an operation that sends an object of
  /// [properties], takes [parameters] and gets [headers], and one for each
  /// of [operationIds].
  ApiModel read({
    Map<String, Object?> schemas = const {},
    Map<String, Object?> properties = const {},
    List<String> parameters = const [],
    List<String> headers = const [],
    List<String> operationIds = const [],
    GenerateOptions options = const GenerateOptions(),
  }) {
    const text = {'type': 'string'};
    const done = {
      '204': {'description': ''},
    };
    return buildModel(
      jsonEncode({
        'openapi': '3.1.0',
        'components': {
          'schemas': {
            ...schemas,
            'Sent': {'type': 'object', 'properties': properties},
          },
        },
        'paths': {
          '/sent': {
            'put': {
              'parameters': [
                for (final name in parameters)
                  {'name': name, 'in': 'query', 'schema': text},
              ],
              'requestBody': {
                'content': {
                  'application/json': {
                    'schema': {r'$ref': '#/components/schemas/Sent'},
                  },
                },
              },
              'responses': {
                '204': {
                  'description': '',
                  'headers': {
                    for (final name in headers) name: {'schema': text},
                  },
                },
              },
            },
          },
          for (final (i, id) in operationIds.indexed)
            '/$i': {
              'get': {'operationId': id, 'responses': done},
            },
        },
      }),
      url: Uri.parse('file:///api/openapi.json'),
      options: options,
    );
  }

  /// The names the schemas [names] get, which are strings.
  List<String> types(
    List<String> names, [
    GenerateOptions options = const GenerateOptions(),
  ]) {
    final model = read(
      schemas: {
        for (final name in names) name: {'type': 'string'},
      },
      properties: {
        for (final name in names)
          'a $name': {r'$ref': '#/components/schemas/$name'},
      },
      options: options,
    );
    return [for (final decl in model.decls.whereType<AliasDecl>()) decl.name];
  }

  List<String> numbered(List<String> names) => [for (final n in names) '${n}2'];
  List<String> marked(List<String> names) => [for (final n in names) '$n\$'];

  test('a type is not named as one the generated code names', () {
    const names = [
      'Object', 'String', 'List', 'Map', 'MapEntry', 'Never', 'Null', //
      'FormatException', 'Uint8List', 'Iterable', 'Future', 'FutureOr', 'Uri',
      'Deprecated', 'Function', 'Record', 'Enum', 'StateError', 'Set',
      'UnsupportedError', 'ArgumentError', 'Exception', 'StringBuffer', 'Type',
      'Stream', 'IgataTResult', 'IgataT', 'IgataR',
    ];
    expect(types(names), numbered(names));
  });

  test("a type is not named as one of the runtime's or the models'", () {
    const names = [
      'IgataClient', 'IgataSend', 'IgataOperation', 'IgataQueryOperation', //
      'IgataMutationOperation', 'IgataResult', 'IgataDataResult',
      'IgataOtherResult', 'IgataStatusException', 'IgataResponseBodyException',
      'IgataResponseHeaderException', 'IgataPathParameterError',
      'IgataRawRequest', 'IgataRawResponse', 'IgataHttpFetch',
      'IgataMultipartPart', 'IgataPartHeader', 'IgataBinaryContent',
      'IgataServerSentEvent', 'IgataOmittable', 'IgataOmitted', 'IgataPresent',
    ];
    expect(types(names), numbered(names));
  });

  test("a type is not named as one of the API's own", () {
    const api = [
      'ApiSchema', 'ApiClient', 'ApiOperationBase', 'ApiServers', //
      'ApiOperations',
    ];
    const shop = [
      'ShopSchema', 'ShopClient', 'ShopOperationBase', 'ShopServers', //
      'ShopOperations',
    ];
    expect(types([...api, ...shop]), [...numbered(api), ...shop]);
    expect(types([...api, ...shop], const GenerateOptions(name: 'Shop')), [
      ...api,
      ...numbered(shop),
    ]);
  });

  test('a property named as a Dart word or a member of a class gets a '
      r'$', () {
    const names = [
      ...words,
      'hashCode', 'runtimeType', 'toString', 'noSuchMethod', 'toJson', //
      'fromJson', 'copyWith', 'identical', 'override',
    ];
    final model = read(
      properties: {
        for (final name in names) name: {'type': 'string'},
      },
    );
    final [sent] = model.decls.whereType<ClassDecl>().toList();
    expect([for (final f in sent.fields) f.name], marked(names));
  });

  test('a freezed class reads a field named as something its library imports '
      'as its own', () {
    // Of dart:core, and of freezed_annotation, which exports meta and
    // json_annotation.
    const names = [
      'deprecated', 'identityHashCode', 'print', 'unfreezed', //
      'alwaysThrows', 'awaitNotRequired', 'checked', 'doNotStore',
      'doNotSubmit', 'experimental', 'factory', 'immutable', 'internal',
      'isTest', 'isTestGroup', 'literal', 'mustBeConst', 'mustBeOverridden',
      'mustCallSuper', 'nonVirtual', 'optionalTypeArgs', 'protected',
      'redeclare', 'reopen', 'required', 'sealed', 'virtual',
      'visibleForOverriding', 'visibleForTesting',
    ];
    final models = generate(
      jsonEncode({
        'openapi': '3.1.0',
        'paths': {
          '/sent': {
            'put': {
              'requestBody': {
                'content': {
                  'application/json': {
                    'schema': {r'$ref': '#/components/schemas/Sent'},
                  },
                },
              },
              'responses': {
                '204': {'description': ''},
              },
            },
          },
        },
        'components': {
          'schemas': {
            'Sent': {
              'type': 'object',
              'required': [...names, 'note'],
              'properties': {
                for (final name in [...names, 'note']) name: {'type': 'string'},
              },
            },
          },
        },
      }),
      url: Uri.parse('file:///api/openapi.json'),
      options: const GenerateOptions(serializer: Serializer.freezed),
    ).files[modelsFile]!;
    for (final name in names) {
      expect(models, contains("'$name': this.$name,"));
    }
    expect(models, contains("'note': note,"));
  });

  test('an enum value named as a Dart word or a member of an enum gets a '
      r'$', () {
    const names = [
      ...words,
      'values', 'index', 'json', 'compareTo', 'hashCode', 'runtimeType', //
      'toString', 'noSuchMethod', 'toJson', 'fromJson', 'override',
    ];
    final model = read(
      properties: {
        'mode': {'enum': names},
      },
    );
    final [mode] = model.decls.whereType<EnumDecl>().toList();
    expect([for (final v in mode.values) v.name], marked(names));
  });

  test("a parameter named as a member of the operation's class is "
      'numbered', () {
    const names = [
      'server', 'body', 'contentType', 'method', 'pathSegments', //
      'queryParametersAll', 'toRawRequest', 'decodeResponse', 'readsStream',
      'send',
    ];
    final model = read(parameters: names);
    expect([
      for (final p in model.operations.single.params) p.name,
    ], numbered(names));
  });

  test("a response header named as a member of its result's variant is "
      'numbered', () {
    const names = [
      'status', 'response', 'data', 'dataOrThrow', 'dataOrNull', 'when', //
      'maybeWhen',
    ];
    final model = read(headers: names);
    final [response] = model.operations.single.responses;
    expect([for (final h in response.headers) h.name], numbered(names));
  });

  test('an operation named as a Dart word or a member of the client gets a '
      r'$', () {
    const names = [
      ...words,
      'send', 'baseUrl', 'withFetch', 'withHeaders', 'withContext', //
      'withSend', 'hashCode', 'runtimeType', 'toString', 'noSuchMethod',
    ];
    final model = read(operationIds: names);
    final operations = model.operations.skip(1);
    expect([for (final op in operations) op.member], marked(names));
    expect(operations.map((op) => op.className), contains('SendOperation'));
  });
}
