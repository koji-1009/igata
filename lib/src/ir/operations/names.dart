/// What operations are named by: their `operationId`, unique in the
/// document, or their method and path; a name several would take numbered.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../name_allocator.dart';
import 'paths.dart';

/// Names the extension's methods must not take: the client's members, which
/// would hide them.
const _extensionMembers = {
  'send', 'baseUrl', 'withFetch', 'withHeaders', 'withContext', 'withSend', //
  'hashCode', 'runtimeType', 'toString', 'noSuchMethod',
};

/// The name the operation [op], [method] at [path], would take: its
/// `operationId`, else its method and path, in camelCase, with `$` after it
/// where it is a reserved word or a member of the client.
String operationBase(Node op, String method, String path) {
  final id = op.map!['operationId'];
  final raw = id is String && words(id).isNotEmpty
      ? id
      : methodPath(method, path);
  final base = camelCase(raw);
  return reservedWords.contains(base) || _extensionMembers.contains(base)
      ? '$base\$'
      : base;
}

/// The names of the operations [found] (method; path; where to warn),
/// which would be [bases]: a name several would take (as `/user-groups`
/// and `/user_groups` do) is the first's by method, then by path, as
/// written, and the others are numbered in that order, past every name
/// taken, with a warning in [diagnostics].
List<String> operationNames(
  Diagnostics diagnostics,
  List<(String, String, String)> found,
  List<String> bases,
) {
  final byBase = <String, List<int>>{};
  for (var i = 0; i < bases.length; i++) {
    (byBase[bases[i]] ??= []).add(i);
  }
  for (final group in byBase.values) {
    group.sort((a, b) {
      final (methodA, whereA, _) = found[a];
      final (methodB, whereB, _) = found[b];
      final byMethod = methodA.compareTo(methodB);
      return byMethod != 0 ? byMethod : whereA.compareTo(whereB);
    });
  }
  final members = NameAllocator(byBase.keys);
  final names = List.of(bases);
  for (final MapEntry(key: base, value: group) in byBase.entries) {
    final (firstMethod, firstWhere, _) = found[group.first];
    for (final i in group.skip(1)) {
      final name = names[i] = members.allocate(base);
      diagnostics.warn(
        found[i].$3,
        'named $name, as ${displayMethod(firstMethod)} $firstWhere is named '
        '$base',
      );
    }
  }
  return names;
}

/// The `operationId`s of the operations, which OpenAPI requires to be
/// unique.
final class OperationIds {
  /// Where each `operationId` describes an operation.
  final Map<String, Node> _ids = {};

  /// Notes the `operationId` of [op], the operation described at [described]
  /// (a path's method); one another operation has is an error, also where it
  /// is the same Operation Object, reached through a Path Item two paths
  /// share, which describes an operation under each.
  void check(Node op, Node described) {
    final id = op.map!['operationId'];
    if (id != null && id is! String) {
      throw GenerateError(
        op.child('operationId').at,
        'operationId must be a string',
      );
    }
    if (id is String) {
      final known = _ids[id];
      if (known != null && known.key != described.key) {
        throw GenerateError(
          described.at,
          'operationId ${_quote(id)} is also ${known.at}\'s; OpenAPI '
          'requires it to be unique',
        );
      }
      _ids[id] = described;
    }
  }
}

String _quote(String s) => '"${s.replaceAll('"', r'\"')}"';
