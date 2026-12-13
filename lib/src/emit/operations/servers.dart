/// The servers of the API, or of an operation: a function for each.
library;

import '../../ir/operations/operation_ir.dart';
import '../../ir/operations/servers.dart';
import '../../ir/semantics_ir.dart';
import '../code_writer.dart';

/// Writes [className], a function for each of [servers].
void writeServers(CodeWriter w, List<ServerIR> servers, String className) {
  w.block('abstract final class $className {', () {
    for (var i = 0; i < servers.length; i++) {
      final s = servers[i];
      if (i > 0) w.line();
      w.doc(Doc(description: s.description), ['`${s.url}`']);
      final names = {
        for (final (raw, dart, _, _) in s.variables) dartStringBody(raw): dart,
      };
      final body = dartStringBody(s.url);
      // Each variable the URL names is one of the server's.
      final url = body.replaceAllMapped(
        serverVariable,
        (m) => interpolated(names[m[1]]!, body.substring(m.end)),
      );
      if (s.variables.isEmpty) {
        w.line("static Uri ${s.name}() => Uri.parse('$url');");
        continue;
      }
      w.block('static Uri ${s.name}({', () {
        for (final (_, dart, d, _) in s.variables) {
          w.line(
            d == null
                ? 'required String $dart,'
                : 'String $dart = ${dartString(d)},',
          );
        }
      }, '}) {');
      w.indent(() {
        for (final (raw, dart, _, values) in s.variables) {
          if (values == null) continue;
          w.line(
            'if (!const <String>[${values.map(dartString).join(', ')}].contains($dart)) '
            'throw ArgumentError.value($dart, ${dartString(raw)}, '
            "'not one of the server variable\\'s values');",
          );
        }
        w.line("return Uri.parse('$url');");
      });
      w.line('}');
    }
  });
}
