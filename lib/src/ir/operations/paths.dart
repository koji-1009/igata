/// The Path Items of `paths` and the operations they describe.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';

/// The Path Item's fixed fields that are operations (but `query`, of 3.2).
const methods = [
  'get',
  'put',
  'post',
  'delete',
  'options',
  'head',
  'patch',
  'trace',
];

/// The methods HTTP defines as safe.
const safeMethods = {'GET', 'HEAD', 'OPTIONS', 'TRACE', 'QUERY'};

/// Whether [method] is GET or HEAD, on which a browser cannot send a
/// request body and OpenAPI 3.0 has consumers ignore one. A body on the
/// other methods is kept, DELETE's in 3.0 too, although 3.0 has consumers
/// ignore it where HTTP/1.1 leaves its meaning open: clients send it, and
/// APIs require it (GitHub's, in its 3.0 description as in its 3.1 one).
bool getOrHead(String method) => method == 'GET' || method == 'HEAD';

/// A segment that is one template expression (`{id}`).
final _segmentTemplate = RegExp(r'^\{([^}]*)\}$');

/// Whether [method] is a Path Item's fixed field: one of [methods], or
/// `query`.
bool isFixed(String method) => methods.contains(method) || method == 'query';

/// [method] as an operation's is written: a fixed field's in capitals.
String displayMethod(String method) =>
    isFixed(method) ? method.toUpperCase() : method;

/// What an operation of [method] at [path] is named after, without an
/// `operationId`: the method and the path's segments, a parameter's as
/// `By` it.
String methodPath(String method, String path) {
  final parts = <String>[method.toLowerCase()];
  for (final segment in path.split('/')) {
    if (segment.isEmpty) continue;
    final param = _segmentTemplate.firstMatch(segment);
    if (param != null) {
      parts.add('By ${param[1]}');
    } else {
      parts.add(segment);
    }
  }
  return parts.join(' ');
}

/// The Path Item at [node], and those its `$ref`s refer to.
List<Node> pathItem(Document document, Node node) {
  final layers = <Node>[];
  var current = node;
  final seen = <String>{};
  while (true) {
    final m = current.map;
    if (m == null) {
      throw GenerateError(current.at, 'a path item must be an object');
    }
    layers.add(current);
    final ref = m[r'$ref'];
    if (ref is! String) break;
    if (!seen.add(current.key)) {
      throw GenerateError(current.at, r'the $ref refers to itself');
    }
    current = document.resolve(current, ref);
  }
  // A field in two layers is undefined.
  for (var i = 0; i < layers.length; i++) {
    for (var j = i + 1; j < layers.length; j++) {
      for (final key in layers[i].map!.keys) {
        if (key == r'$ref' ||
            key == 'summary' ||
            key == 'description' ||
            key.startsWith('x-')) {
          continue;
        }
        if (layers[j].map!.containsKey(key)) {
          throw GenerateError(
            layers[i].child(key).at,
            '$key is both next to \$ref and in the Path Item it refers to; '
            'OpenAPI leaves which one applies undefined',
          );
        }
      }
    }
  }
  return layers;
}

/// Where the Path Item at [item], as it is written (a `$ref` or not),
/// describes its operation of [method] (as [operationsOf] gives it).
Node described(Node item, String method) => isFixed(method)
    ? item.child(method)
    : item.child('additionalOperations').child(method);

/// The operations the Path Item [layers] describe, by method: `query` and
/// `additionalOperations` where [v32].
Iterable<(String, Node)> operationsOf(
  List<Node> layers, {
  required bool v32,
}) sync* {
  for (final method in [...methods, if (v32) 'query']) {
    for (final layer in layers) {
      final op = layer.member(method);
      if (op == null) continue;
      if (op.map == null) {
        throw GenerateError(op.at, 'an operation must be an object');
      }
      yield (method, op);
    }
  }
  if (!v32) return;
  for (final layer in layers) {
    final extra = layer.member('additionalOperations');
    if (extra == null) continue;
    final m = extra.map;
    if (m == null) {
      throw GenerateError(extra.at, 'additionalOperations must be an object');
    }
    for (final method in m.keys) {
      // The method sent is the key as written, so `Patch` is another
      // method; `patch` and `PATCH` are the Path Item's field.
      final field = [
        ...methods,
        'query',
      ].where((f) => method == f || method == f.toUpperCase()).firstOrNull;
      if (field != null) {
        throw GenerateError(
          extra.child(method).at,
          '$method is the Path Item\'s $field field, so '
          'additionalOperations must not have it',
        );
      }
      final op = extra.child(method);
      if (op.map == null) {
        throw GenerateError(op.at, 'an operation must be an object');
      }
      yield (method, op);
    }
  }
}
