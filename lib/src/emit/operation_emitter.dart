/// The operations library: its imports, the schema's base class and one
/// class per operation. What an operation sends, reads and returns, its
/// sealed result, the extension and the servers are written by the
/// libraries under `operations/`.
library;

import '../ir/nominal_ir.dart';
import '../ir/operations/operation_ir.dart';
import '../ir/semantics_ir.dart';
import 'code_writer.dart';
import 'codec.dart';
import 'operations/extension.dart';
import 'operations/requests.dart';
import 'operations/responses.dart';
import 'operations/results.dart';
import 'operations/servers.dart';
import 'operations/types.dart';

/// The operations library's source.
String emitOperations({
  required List<OperationIR> operations,
  required List<ServerIR> servers,
  required String name,
  required String clientImport,
  required String modelsImport,
  required List<String> header,
}) {
  final codec = Codec(inModels: false);
  final body = CodeWriter();
  final schema = '${name}Schema';
  final base = '${name}OperationBase';
  body
    ..line()
    ..line('/// The operations of the API, as one type: [${name}Client] sends')
    ..line("/// this API's operations and no other's.")
    ..line('typedef $schema = $base<Object?>;')
    ..line()
    ..line(
      operations.isEmpty
          ? '/// The client of the API.'
          : '/// The client of the API: [${name}Operations] are its methods.',
    )
    ..line('typedef ${name}Client = IgataClient<$schema>;')
    ..line()
    ..line('/// An operation of the API, with the result [IgataR].')
    ..block(
      'sealed class $base<IgataR> implements IgataOperation<$schema, IgataR> {',
      () => body
        // The runtime this code is written against: another one fails here.
        ..line('const $base() : assert(igataRuntimeVersion1 == 1);')
        ..line()
        ..line('@override')
        ..line('bool readsStream(IgataRawResponse response) => false;'),
    );
  for (final op in operations) {
    body.line();
    _operation(body, codec, op, schema, base);
    body.line();
    writeResult(body, codec, op);
    if (op.servers.isNotEmpty) {
      body
        ..line()
        ..line(
          '/// The servers of `${op.method} ${op.path}`: it is sent to its '
          '`server`, in place of',
        )
        ..line("/// the client's base URL.");
      writeServers(body, op.servers, op.serversName);
    }
  }
  if (operations.isNotEmpty) {
    body.line();
    writeExtension(body, codec, operations, name);
  }
  if (servers.isNotEmpty) {
    body
      ..line()
      ..line("/// The API description's servers.");
    writeServers(body, servers, '${name}Servers');
  }
  codec.writeHelpers(body);
  final out = CodeWriter();
  header.forEach(out.line);
  // A required value that admits none makes an operation no call can make, or
  // a stream without items: the code that reads it is never run.
  if (unmakeable(operations)) {
    out.line('// ignore_for_file: dead_code, receiver_of_type_never');
  }
  out.line();
  if (codec.usesBytes) out.line("import 'dart:typed_data';");
  if (codec.usesBytes) out.line();
  out.line('import ${dartString(clientImport)};');
  if (usesModels(operations)) {
    out.line('import ${dartString(modelsImport)};');
  }
  return (out..append(body)).toString();
}

void _operation(
  CodeWriter w,
  Codec codec,
  OperationIR op,
  String schema,
  String base,
) {
  final r = op.resultName;
  final kind = op.safe ? 'IgataQueryOperation' : 'IgataMutationOperation';
  w
    ..doc(op.doc, ['`${op.method} ${op.path}`'])
    ..deprecated(op.doc);
  final body = op.body;
  // Each field: its name, Dart type (none for `server`, a `Uri`), whether
  // it is required, and its documentation.
  final fields = <(String, DartType?, bool, Doc)>[
    if (op.servers.isNotEmpty)
      (
        'server',
        null,
        true,
        Doc(
          description:
              "Where the operation is sent, in place of the client's base "
              'URL: one of [${op.serversName}], or another URL that serves '
              'it.',
        ),
      ),
    for (final p in op.params) (p.name, p.type, p.required, p.doc),
    if (body != null) ...[
      ('body', body.type, body.required, body.doc),
      if (body.named)
        (
          'contentType',
          const PrimType(Prim.string, nullable: true),
          false,
          Doc(description: contentTypeDoc(body)),
        ),
      for (final h in body.partHeaders)
        (h.name, h.fieldType, h.required, h.header.doc),
    ],
  ];
  w.block(
    'final class ${op.className} extends $base<$r> implements $kind<$schema, $r> {',
    () {
      w.line('/// Creates the operation.');
      if (fields.isEmpty) {
        w.line('const ${op.className}();');
      } else {
        w.block('const ${op.className}({', () {
          for (final (name, _, required, _) in fields) {
            w.line(required ? 'required this.$name,' : 'this.$name,');
          }
        }, '});');
      }
      for (final (name, type, _, doc) in fields) {
        w
          ..line()
          ..doc(doc)
          ..deprecated(doc)
          ..line('final ${type == null ? 'Uri' : codec.typeName(type)} $name;');
      }
      w
        ..line()
        ..line('@override')
        ..line('String get method => ${dartString(op.method)};')
        ..line();
      writePathSegments(w, codec, op);
      w.line();
      writeQuery(w, codec, op);
      w
        ..line()
        ..line('@override')
        ..line(
          'Map<String, List<String>> get queryParametersAll => '
          'igataQueryParametersAll(_query);',
        )
        ..line();
      writeToRawRequest(w, codec, op);
      w.line();
      writeDecodeResponse(w, codec, op);
      // Equality.
      w
        ..line()
        ..line('@override');
      if (fields.isEmpty) {
        w
          ..line('bool operator ==(Object other) => other is ${op.className};')
          ..line()
          ..line('@override')
          ..line('int get hashCode => ${dartString(op.className)}.hashCode;');
      } else {
        w.line('bool operator ==(Object other) =>');
        w.indent(() {
          w
            ..line('identical(this, other) ||')
            ..line('other is ${op.className} &&');
          for (var i = 0; i < fields.length; i++) {
            final (name, type, _, _) = fields[i];
            final mine = qualified(name, const {'other'});
            w.line(
              '    ${type == null ? '$mine == other.$name' : codec.equals(type, mine, 'other.$name')}'
              '${i == fields.length - 1 ? ';' : ' &&'}',
            );
          }
        });
        final hashes = [
          for (final (name, type, _, _) in fields)
            type == null ? name : codec.hash(type, name),
        ];
        w
          ..line()
          ..line('@override')
          ..line('int get hashCode => Object.hashAll([${hashes.join(', ')}]);');
      }
      w
        ..line()
        ..line('@override')
        ..block('String toString() {', () {
          w
            ..line('final query = igataQueryString(_query);')
            ..line(
              "return '${dartStringBody(op.className)}(\$method "
              "/\${pathSegments.join('/')}\${query.isEmpty ? '' : '?\$query'})';",
            );
        });
    },
  );
}
