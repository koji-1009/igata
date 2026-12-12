// The CLI as a process: the exit code bin/igata.dart sets, the streams and
// the files on disk.
import 'package:cli_util/cli_util.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:test_descriptor/test_descriptor.dart' as d;
import 'package:test_process/test_process.dart';
import 'package:igata/src/templates/templates.dart';
import 'package:igata/igata.dart';

const document = r'''
{
  "openapi": "3.1.0",
  "info": { "title": "Pets", "version": "1" },
  "paths": {
    "/pets": {
      "get": {
        "operationId": "listPets",
        "responses": {
          "200": {
            "description": "The pets.",
            "content": { "application/json": { "schema": { "$ref": "#/components/schemas/Pet" } } }
          }
        }
      }
    }
  },
  "components": {
    "schemas": {
      "Pet": { "type": "object", "properties": { "name": { "type": "string" } } }
    }
  }
}
''';

final script = p.absolute('bin', 'igata.dart');
final packages = p.absolute('.dart_tool', 'package_config.json');

/// Runs bin/igata.dart with [args] in the sandbox.
Future<TestProcess> igata(List<String> args) => TestProcess.start(
  dartExecutable!,
  ['run', '--packages=$packages', script, ...args],
  workingDirectory: d.sandbox,
);

void main() {
  test('--version exits 0 with the version on stdout', () async {
    final process = await igata(['--version']);
    await expectLater(process.stdout, emits('igata $packageVersion'));
    await expectLater(process.stdout, emitsDone);
    await expectLater(process.stderr, emitsDone);
    await process.shouldExit(0);
  });

  test('generate writes the files and exits 0', () async {
    await d.file('openapi.json', document).create();
    final process = await igata(['generate', 'openapi.json', '-o', 'lib/api']);
    await expectLater(
      process.stdout,
      emitsInOrder([
        'wrote lib/api/api.dart',
        'wrote lib/api/models.igata.dart',
        'wrote lib/api/operations.igata.dart',
        'wrote lib/api/client.dart',
        emitsDone,
      ]),
    );
    await expectLater(process.stderr, emitsDone);
    await process.shouldExit(0);
    await d.dir('lib/api', [
      d.file('api.dart', isNotEmpty),
      d.file('models.igata.dart', isNotEmpty),
      d.file('operations.igata.dart', isNotEmpty),
      d.file(
        'client.dart',
        '// Written by igata $packageVersion. This file is yours to edit.\n'
            '$clientTemplate',
      ),
    ]).validate();
  });

  test('generate - reads the document from stdin', () async {
    final process = await igata(['generate', '-', '-o', 'lib/api']);
    process.stdin.write(document);
    await process.stdin.close();
    await expectLater(
      process.stdout,
      emitsInOrder([
        'wrote lib/api/api.dart',
        'wrote lib/api/models.igata.dart',
        'wrote lib/api/operations.igata.dart',
        'wrote lib/api/client.dart',
        emitsDone,
      ]),
    );
    await expectLater(process.stderr, emitsDone);
    await process.shouldExit(0);
  });

  test('a usage error exits 64 with the message on stderr', () async {
    final process = await igata([]);
    await expectLater(process.stderr, emits('Missing command.'));
    await expectLater(process.stdout, emitsDone);
    await process.shouldExit(64);
  });

  test('a document error exits 65', () async {
    await d.file('openapi.json', '{}').create();
    final process = await igata(['generate', 'openapi.json', '-o', 'out']);
    await expectLater(process.stderr, emits(isNotEmpty));
    await expectLater(process.stdout, emitsDone);
    await process.shouldExit(65);
    await d.nothing('out').validate();
  });

  test('an input that is not there exits 78', () async {
    final process = await igata(['generate', 'nope.json', '-o', 'out']);
    await expectLater(
      process.stderr,
      emits('nope.json: no such file or directory'),
    );
    await expectLater(process.stdout, emitsDone);
    await process.shouldExit(78);
  });
}
