/// The servers of a document, a path item or an operation.
library;

import '../../diagnostics.dart';
import '../../loader/document.dart';
import '../name_allocator.dart';
import 'operation_ir.dart';

/// A variable in a server's URL (`{region}`).
final serverVariable = RegExp(r'\{([^{}]*)\}');

/// The document's `servers`: without them, or with none, one whose URL is
/// `/`, as OpenAPI says.
List<ServerIR> documentServers(Document document) {
  final s = document.root.member('servers');
  final list = s == null ? const <ServerIR>[] : serverList(s);
  return list.isEmpty ? [ServerIR('server1', '/', null, const [])] : list;
}

/// The `servers` that serve the operation [op] in place of the
/// document's: its own, or else its path item's (in [layers]); an empty
/// array is read as absent.
Node? serversOf(Node op, List<Node> layers) {
  for (final owner in [op, ...layers]) {
    final servers = owner.member('servers');
    if (servers == null) continue;
    final list = servers.list;
    if (list == null) {
      throw GenerateError(servers.at, 'servers must be an array');
    }
    if (list.isNotEmpty) return servers;
  }
  return null;
}

/// The servers of the `servers` array [s].
List<ServerIR> serverList(Node s) {
  final list = s.list;
  if (list == null) throw GenerateError(s.at, 'servers must be an array');
  final out = <ServerIR>[];
  for (var i = 0; i < list.length; i++) {
    final server = s.child('$i');
    final m = server.map;
    if (m == null) {
      throw GenerateError(server.at, 'a server must be an object');
    }
    final url = m['url'];
    if (url is! String) {
      throw GenerateError(server.at, 'a server must have a url');
    }
    final description = m['description'];
    final variables = <(String, String, String?, List<String>?)>[];
    final vars = m['variables'];
    final varNames = NameAllocator();
    if (vars is Map<String, Object?>) {
      final at = server.child('variables');
      for (final entry in vars.entries) {
        final v = entry.value;
        final variable = at.child(entry.key);
        if (v is! Map<String, Object?>) {
          throw GenerateError(
            variable.at,
            'a server variable must be an object',
          );
        }
        if (!v.containsKey('default')) {
          throw GenerateError(
            variable.at,
            'a server variable must have a default',
          );
        }
        final d = v['default'];
        if (d is! String) {
          throw GenerateError(
            variable.child('default').at,
            'default must be a string',
          );
        }
        final e = v['enum'];
        variables.add((
          entry.key,
          memberName(entry.key, varNames),
          d,
          // Only the strings it lists are values of the variable.
          e is List<Object?>
              ? [
                  for (final x in e)
                    if (x is String) x,
                ]
              : null,
        ));
      }
    }
    // A name in braces variables does not have has no default: OpenAPI
    // does not require it there, so its value is the caller's.
    for (final match in serverVariable.allMatches(url)) {
      final raw = match[1]!;
      if (!variables.any((v) => v.$1 == raw)) {
        variables.add((raw, memberName(raw, varNames), null, null));
      }
    }
    out.add(
      ServerIR(
        'server${i + 1}',
        url,
        description is String ? description : null,
        variables,
      ),
    );
  }
  return out;
}
