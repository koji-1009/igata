/// The API's operations as methods of its client.
library;

import '../../ir/operations/operation_ir.dart';
import '../code_writer.dart';
import '../codec.dart';

/// Writes the extension `${name}Operations` on `${name}Client`: a method
/// for each of [operations] that sends it.
void writeExtension(
  CodeWriter w,
  Codec codec,
  List<OperationIR> operations,
  String name,
) {
  w
    ..line("/// The API's operations as methods of its client.")
    ..block('extension ${name}Operations on ${name}Client {', () {
      for (var i = 0; i < operations.length; i++) {
        final op = operations[i];
        if (i > 0) w.line();
        w
          ..doc(op.doc, ['`${op.method} ${op.path}`'])
          ..deprecated(op.doc);
        final fields = [
          if (op.servers.isNotEmpty) ('server', 'Uri', true),
          for (final p in op.params)
            (p.name, codec.typeName(p.type), p.required),
          if (op.body case final body?) ...[
            ('body', codec.typeName(body.type), body.required),
            if (body.named) ('contentType', 'String?', false),
            for (final h in body.partHeaders)
              (h.name, codec.typeName(h.fieldType), h.required),
          ],
        ];
        if (fields.isEmpty) {
          w.line(
            'Future<${op.resultName}> ${op.member}() => '
            'send(const ${op.className}());',
          );
          continue;
        }
        w.block('Future<${op.resultName}> ${op.member}({', () {
          for (final (n, t, required) in fields) {
            w.line(required ? 'required $t $n,' : '$t $n,');
          }
        }, '}) =>');
        w.indent(() {
          w.line(
            'send(${op.className}(${fields.map((f) => '${f.$1}: ${f.$1}').join(', ')}));',
          );
        });
      }
    });
}
