// Generates a typed client from an OpenAPI document with igata's library API.
//
// Most projects run the CLI instead:
//
//   dart pub add dev:igata
//   dart run igata init -o lib/api -a http
//   dart run igata generate openapi.yaml -o lib/api
//
// Run this example as `dart run example/igata_example.dart <output directory>`.
import 'dart:io';

import 'package:igata/igata.dart';

const document = r'''
openapi: 3.1.0
info:
  title: Pets
  version: 1.0.0
servers:
  - url: https://api.example.com
paths:
  /pets/{id}:
    get:
      operationId: getPet
      parameters:
        - name: id
          in: path
          required: true
          schema:
            type: integer
      responses:
        '200':
          description: The pet.
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/Pet'
        '404':
          description: No such pet.
components:
  schemas:
    Pet:
      type: object
      required: [id, name]
      properties:
        id:
          type: integer
        name:
          type: string
        tag:
          type: [string, 'null']
''';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln(
      'usage: dart run example/igata_example.dart <output directory>',
    );
    exitCode = 64;
    return;
  }
  final output = Directory(args.single)..createSync(recursive: true);
  try {
    final result = generate(
      document,
      url: Uri.file('${Directory.current.path}/openapi.yaml'),
      options: const GenerateOptions(serializer: Serializer.plain),
    );
    for (final warning in result.warnings) {
      stderr.writeln('${warning.at}: warning: ${warning.message}');
    }
    // api.dart, models.igata.dart and operations.igata.dart.
    for (final MapEntry(:key, :value) in result.files.entries) {
      File('${output.path}/$key').writeAsStringSync(value);
      stdout.writeln('wrote ${output.path}/$key');
    }
    // The generated code runs on the runtime, client.dart, which
    // `dart run igata init -o <output directory>` writes.
  } on GenerateError catch (e) {
    stderr.writeln('${e.at}: ${e.message}');
    exitCode = 65;
  }
}
