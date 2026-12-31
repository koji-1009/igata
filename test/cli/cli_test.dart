// The CLI in memory: arguments, config, files, streams and exit codes.
import 'dart:io';
import 'dart:typed_data';

import 'package:igata/igata.dart';
import 'package:igata/src/templates/templates.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/memory_io.dart';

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

const warned = r'''
{
  "openapi": "3.1.0",
  "info": { "title": "Names", "version": "1" },
  "paths": {},
  "components": {
    "schemas": {
      "Name": { "type": "string", "not": { "const": "" } },
      "Pair": { "type": "array", "prefixItems": [{ "type": "string" }, { "type": "integer" }], "items": false }
    }
  }
}
''';

/// A 3.0 property whose `nullable` adds `null` only where read loosely.
const loose = r'''
{
  "openapi": "3.0.3",
  "info": { "title": "Pets", "version": "1" },
  "paths": {
    "/pet": {
      "get": {
        "responses": {
          "200": {
            "description": "The pet.",
            "content": { "application/json": { "schema": { "$ref": "#/components/schemas/Pet" } } }
          }
        }
      }
    }
  },
  "components": {
    "schemas": {
      "Pet": { "type": "object", "properties": { "kind": { "type": "string", "enum": ["a", "b"], "nullable": true } } }
    }
  }
}
''';

const referencing = r'''
{
  "openapi": "3.1.0",
  "info": { "title": "Users", "version": "1" },
  "paths": {},
  "components": {
    "schemas": {
      "User": { "$ref": "common.json#/components/schemas/User" }
    }
  }
}
''';

final generated = [
  p.join('out', 'api.dart'),
  p.join('out', 'models.igata.dart'),
  p.join('out', 'operations.igata.dart'),
  p.join('out', 'client.dart'),
];

/// [source] as a file the project owns is written: after the line naming
/// igata and its version.
String owned(String source) =>
    '// Written by igata $packageVersion. This file is yours to edit.\n'
    '$source';

void main() {
  group('igata', () {
    test('--version prints the version on stdout', () async {
      final io = MemoryIo();
      expect(await io.run(['--version']), 0);
      expect(io.stdout, 'igata $packageVersion\n');
      expect(io.stderr, '');
    });

    test('--help prints the usage on stdout', () async {
      final io = MemoryIo();
      expect(await io.run(['--help']), 0);
      expect(io.stdout, contains('Usage: igata <command> [arguments]'));
      expect(io.stderr, '');
    });

    test(
      "--help after a command prints the command's usage on stdout",
      () async {
        for (final command in ['generate', 'init']) {
          final io = MemoryIo();
          expect(await io.run([command, '--help']), 0);
          expect(io.stdout, contains('Usage: igata $command'));
          expect(io.stderr, '');
        }
      },
    );

    test('runs on the process streams without an io', () async {
      // A buffer in memory: nothing to close.
      // ignore: close_sinks
      final out = CapturedStdout();
      final code = await IOOverrides.runZoned(
        () => runIgataCli(['--version']),
        stdout: () => out,
      );
      expect(code, 0);
      expect(out.text, 'igata $packageVersion\n');
    });

    test(
      'no command is a usage error: the message and the usage on stderr',
      () async {
        final io = MemoryIo();
        expect(await io.run([]), 64);
        expect(io.stderr, startsWith('Missing command.\n\n'));
        expect(io.stderr, contains('Usage: igata <command> [arguments]'));
        expect(io.stdout, '');
      },
    );

    test('an unknown command is a usage error', () async {
      final io = MemoryIo();
      expect(await io.run(['make']), 64);
      expect(io.stderr, contains('Usage: igata <command> [arguments]'));
      expect(io.stdout, '');
    });

    test('an internal error exits 70 and points to --verbose', () async {
      final io = BrokenIo();
      expect(
        await runIgataCli(['generate', 'openapi.json', '-o', 'out'], io: io),
        70,
      );
      expect(
        '${io.err}',
        'internal error (a bug in igata): Bad state: broken\n'
            'Run with --verbose for the stack trace.\n',
      );
      expect('${io.out}', '');
    });

    test('--verbose prints the stack trace of an internal error', () async {
      final io = BrokenIo();
      expect(
        await runIgataCli([
          '--verbose',
          'generate',
          'openapi.json',
          '-o',
          'out',
        ], io: io),
        70,
      );
      expect(
        '${io.err}',
        startsWith('internal error (a bug in igata): Bad state: broken\n'),
      );
      expect('${io.err}', contains('package:igata/src/cli/runner.dart'));
      expect('${io.err}', isNot(contains('--verbose')));
    });
  });

  group('generate', () {
    test('writes the client and the runtime next to it', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 0);
      expect(io.writtenByCommand.keys, generated);
      expect(
        io.writtenByCommand[p.join('out', 'client.dart')],
        owned(clientTemplate),
      );
      expect(io.stdout, [for (final path in generated) 'wrote $path\n'].join());
      expect(io.stderr, '');
    });

    test('the first line of each file names the version', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 0);
      for (final path in generated.take(3)) {
        expect(
          io.writtenByCommand[path],
          startsWith('// Generated by igata $packageVersion. Do not edit.\n'),
        );
      }
    });

    test('keeps the runtime that is there', () async {
      final client = p.join('out', 'client.dart');
      final io = MemoryIo(
        files: {'openapi.json': document, client: '// mine\n'},
      );
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 0);
      expect(io.writtenByCommand.keys, generated.take(3));
      expect(io.written[p.join(io.currentDirectory, client)], '// mine\n');
    });

    test('writes no runtime for a package import', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(
        await io.run([
          'generate',
          'openapi.json',
          '-o',
          'out',
          '--client',
          'package:app/client.dart',
        ]),
        0,
      );
      expect(io.writtenByCommand.keys, generated.take(3));
      expect(
        io.writtenByCommand[p.join('out', 'api.dart')],
        contains("export 'package:app/client.dart';"),
      );
    });

    test('writes no runtime for a path to no .dart file', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(
        await io.run([
          'generate',
          'openapi.json',
          '-o',
          'out',
          '--client',
          '../client',
        ]),
        0,
      );
      expect(io.writtenByCommand.keys, generated.take(3));
    });

    test('nullable and format: binary are read as their versions say '
        'without a flag', () async {
      final strictly = MemoryIo(files: {'openapi.json': loose});
      expect(await strictly.run(['generate', 'openapi.json', '-o', 'out']), 0);
      expect(
        strictly.writtenByCommand[p.join('out', 'models.igata.dart')],
        contains('final PetKind? kind;'),
      );
      const binary = r'''
{
  "openapi": "3.1.0",
  "info": { "title": "Files", "version": "1" },
  "paths": {
    "/file": {
      "put": {
        "requestBody": { "content": { "application/json": { "schema": { "$ref": "#/components/schemas/Upload" } } } },
        "responses": { "204": { "description": "Stored." } }
      }
    }
  },
  "components": {
    "schemas": { "Upload": { "type": "string", "format": "binary" } }
  }
}
''';
      final text = MemoryIo(files: {'openapi.json': binary});
      expect(await text.run(['generate', 'openapi.json', '-o', 'out']), 0);
      expect(
        text.writtenByCommand[p.join('out', 'models.igata.dart')],
        contains('typedef Upload = String;'),
      );
    });

    test('a serializer it does not offer is a usage error', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(
        await io.run(['generate', 'openapi.json', '-o', 'out', '-s', 'json']),
        64,
      );
      expect(io.stderr, contains('Usage: igata generate'));
      expect(io.writtenByCommand, isEmpty);
    });

    test('prints warnings and notes on stderr', () async {
      final io = MemoryIo(files: {'openapi.json': warned});
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 0);
      expect(
        io.stderr,
        '#/components/schemas/Name/not: warning: not is ignored: Dart has no '
        'type for what it leaves out\n'
        '#/components/schemas/Pair: info: a list whose items differ by '
        'position is List<Object?> where its length varies\n',
      );
    });

    test('reads igata.yaml in the working directory', () async {
      final io = MemoryIo(
        files: {
          'igata.yaml': 'input: openapi.json\noutput: out\n',
          'openapi.json': document,
        },
      );
      expect(await io.run(['generate']), 0);
      expect(io.writtenByCommand.keys, generated);
    });

    test(
      'reads the paths of the config file -c names relative to it',
      () async {
        final io = MemoryIo(
          files: {
            p.join('api', 'igata.yaml'): 'input: openapi.json\noutput: out\n',
            p.join('api', 'openapi.json'): document,
          },
        );
        expect(await io.run(['generate', '-c', 'api/igata.yaml']), 0);
        expect(io.writtenByCommand.keys, [
          for (final path in generated) p.join('api', path),
        ]);
      },
    );

    test('igata.yaml options win over the defaults', () async {
      final io = MemoryIo(
        files: {
          'igata.yaml': 'input: openapi.json\noutput: out\nname: Core\n',
          'openapi.json': document,
        },
      );
      expect(await io.run(['generate']), 0);
      expect(
        io.writtenByCommand[p.join('out', 'operations.igata.dart')],
        contains('typedef CoreSchema = CoreOperationBase<Object?>;'),
      );
    });

    test('a command-line flag wins over igata.yaml', () async {
      MemoryIo io() => MemoryIo(
        files: {
          'igata.yaml':
              'input: openapi.json\noutput: out\nloose_nullable: true\n',
          'openapi.json': loose,
        },
      );
      final loosely = io();
      expect(await loosely.run(['generate']), 0);
      expect(
        loosely.writtenByCommand[p.join('out', 'models.igata.dart')],
        contains('final IgataOmittable<PetKind?> kind;'),
      );
      final strictly = io();
      expect(await strictly.run(['generate', '--no-loose-nullable']), 0);
      expect(
        strictly.writtenByCommand[p.join('out', 'models.igata.dart')],
        contains('final PetKind? kind;'),
      );
    });

    test('command-line options win over igata.yaml', () async {
      final io = MemoryIo(
        files: {
          'igata.yaml': 'input: openapi.json\noutput: out\nname: Core\n',
          'openapi.json': document,
        },
      );
      expect(await io.run(['generate', '--name', 'Auth']), 0);
      expect(
        io.writtenByCommand[p.join('out', 'operations.igata.dart')],
        contains('typedef AuthSchema = AuthOperationBase<Object?>;'),
      );
    });

    test('no input is a usage error', () async {
      final io = MemoryIo();
      expect(await io.run(['generate', '-o', 'out']), 64);
      expect(
        io.stderr,
        startsWith(
          'Missing input: name the OpenAPI document or set input in '
          'igata.yaml.\n\n',
        ),
      );
      expect(io.stdout, '');
    });

    test('no output is a usage error', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(await io.run(['generate', 'openapi.json']), 64);
      expect(
        io.stderr,
        startsWith(
          'Missing output: give -o <dir> or set output in igata.yaml.\n\n',
        ),
      );
      expect(io.stdout, '');
    });

    test('a second input is a usage error', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(
        await io.run(['generate', 'openapi.json', 'other.json', '-o', 'out']),
        64,
      );
      expect(io.stderr, startsWith('Unexpected argument: other.json\n\n'));
    });

    test('a --name that is no PascalCase type name is a usage error', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(
        await io.run([
          'generate',
          'openapi.json',
          '-o',
          'out',
          '--name',
          'api',
        ]),
        64,
      );
      expect(
        io.stderr,
        startsWith(
          '--name must be a Dart type name in PascalCase, not api.\n\n',
        ),
      );
    });

    test('an empty --client is a usage error', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(
        await io.run(['generate', 'openapi.json', '-o', 'out', '--client', '']),
        64,
      );
      expect(io.stderr, startsWith('--client must be a non-empty URI.\n\n'));
      expect(io.writtenByCommand, isEmpty);
    });

    test('an input that is not there exits 78', () async {
      final io = MemoryIo();
      expect(await io.run(['generate', 'nope.json', '-o', 'out']), 78);
      expect(io.stderr, 'nope.json: no such file or directory\n');
      expect(io.stdout, '');
      expect(io.writtenByCommand, isEmpty);
    });

    test('an input that is not UTF-8 exits 78', () async {
      final io = MemoryIo(
        bytes: {
          'openapi.json': [0xFF],
        },
      );
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 78);
      expect(io.stderr, 'openapi.json: not valid UTF-8\n');
    });

    test('a config file that is not UTF-8 exits 78', () async {
      final io = MemoryIo(
        bytes: {
          'igata.yaml': [0xFF],
        },
      );
      expect(await io.run(['generate']), 78);
      expect(io.stderr, 'igata.yaml: not valid UTF-8\n');
    });

    test('a referenced file that is not UTF-8 exits 65', () async {
      final io = MemoryIo(
        files: {'openapi.json': referencing},
        bytes: {
          'common.json': [0xFF],
        },
      );
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 65);
      expect(
        io.stderr,
        '#/components/schemas/User: cannot read common.json: not valid '
        'UTF-8\n',
      );
    });

    test('a config file -c names that is not there exits 78', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(await io.run(['generate', '-c', 'nope.yaml']), 78);
      expect(io.stderr, 'nope.yaml: no such file or directory\n');
    });

    test('an unknown option in igata.yaml exits 78, located', () async {
      final io = MemoryIo(
        files: {'igata.yaml': 'input: openapi.json\nfoo: 1\n'},
      );
      expect(await io.run(['generate']), 78);
      expect(
        io.stderr,
        'igata.yaml:2:1: unknown option foo (options: input, output, '
        'serializer, name, client, loose_nullable, binary_format)\n',
      );
    });

    test('a syntax error in igata.yaml exits 78, located', () async {
      final io = MemoryIo(files: {'igata.yaml': 'input: a\ninput: b\n'});
      expect(await io.run(['generate']), 78);
      expect(io.stderr, 'igata.yaml:2:1: Duplicate mapping key.\n');
    });

    test('an empty igata.yaml sets no option', () async {
      final io = MemoryIo(files: {'igata.yaml': '', 'openapi.json': document});
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 0);
      expect(io.writtenByCommand.keys, generated);
    });

    test('a igata.yaml that is no mapping exits 78', () async {
      final io = MemoryIo(files: {'igata.yaml': '- input\n'});
      expect(await io.run(['generate']), 78);
      expect(io.stderr, 'igata.yaml: a config file is a mapping of options\n');
    });

    test('a path in igata.yaml that is no text exits 78, located', () async {
      final io = MemoryIo(files: {'igata.yaml': 'input: 1\n'});
      expect(await io.run(['generate']), 78);
      expect(io.stderr, 'igata.yaml:1:8: input must be a non-empty string\n');
    });

    test('an empty path in igata.yaml exits 78, located', () async {
      final io = MemoryIo(files: {'igata.yaml': "output: ''\n"});
      expect(await io.run(['generate']), 78);
      expect(io.stderr, 'igata.yaml:1:9: output must be a non-empty string\n');
    });

    test('a choice igata.yaml does not offer exits 78, located', () async {
      final io = MemoryIo(files: {'igata.yaml': 'serializer: json\n'});
      expect(await io.run(['generate']), 78);
      expect(
        io.stderr,
        'igata.yaml:1:13: serializer must be one of plain, freezed, equatable, not json\n',
      );
    });

    test('a name in igata.yaml that is no PascalCase type name exits 78, '
        'located', () async {
      final io = MemoryIo(
        files: {
          'igata.yaml': 'input: openapi.json\noutput: out\nname: my api\n',
          'openapi.json': document,
        },
      );
      expect(await io.run(['generate']), 78);
      expect(
        io.stderr,
        'igata.yaml:3:7: name must be a Dart type name in PascalCase, not my '
        'api\n',
      );
    });

    test(
      'an option of the wrong kind in igata.yaml exits 78, located',
      () async {
        final io = MemoryIo(files: {'igata.yaml': 'loose_nullable: 1\n'});
        expect(await io.run(['generate']), 78);
        expect(
          io.stderr,
          'igata.yaml:1:17: loose_nullable must be true or false\n',
        );
      },
    );

    test('a file that cannot be written exits 74', () async {
      final [api, models, ...] = generated;
      final io = MemoryIo(files: {'openapi.json': document})
        ..failingWrites.add(models);
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 74);
      expect(io.stderr, '$models: permission denied\n');
      // The files written before it are named.
      expect(io.writtenByCommand.keys, [api]);
      expect(io.stdout, 'wrote $api\n');
    });
  });

  group('generate --check', () {
    /// The files `generate` writes for [document], by path relative to the
    /// working directory.
    Future<Map<String, String>> generatedFiles() async {
      final io = MemoryIo(files: {'openapi.json': document});
      await io.run(['generate', 'openapi.json', '-o', 'out']);
      return io.writtenByCommand;
    }

    test('passes where generate has written the output', () async {
      final io = MemoryIo(
        files: {'openapi.json': document, ...await generatedFiles()},
      );
      expect(
        await io.run(['generate', 'openapi.json', '-o', 'out', '--check']),
        0,
      );
      expect(io.stdout, '');
      expect(io.stderr, '');
    });

    test('exits 1 for each file generate would change, writing none', () async {
      final models = p.join('out', 'models.igata.dart');
      final io = MemoryIo(
        files: {
          'openapi.json': document,
          ...await generatedFiles(),
          models: '// old\n',
        },
      );
      expect(
        await io.run(['generate', 'openapi.json', '-o', 'out', '--check']),
        1,
      );
      expect(io.stderr, '$models: out of date; run igata generate\n');
      expect(io.stdout, '');
      expect(io.written[p.join(io.currentDirectory, models)], '// old\n');
    });

    test('a file that is not there, or not UTF-8, is out of date', () async {
      final [api, models, ...] = generated;
      final files = await generatedFiles()
        ..remove(api)
        ..remove(models);
      final io = MemoryIo(
        files: {'openapi.json': document, ...files},
        bytes: {
          models: [0xFF],
        },
      );
      expect(
        await io.run(['generate', 'openapi.json', '-o', 'out', '--check']),
        1,
      );
      expect(
        io.stderr,
        '$api: out of date; run igata generate\n'
        '$models: out of date; run igata generate\n',
      );
      expect(io.writtenByCommand, isEmpty);
    });

    test('the runtime is not compared, there or not', () async {
      final client = p.join('out', 'client.dart');
      final files = await generatedFiles()
        ..remove(client);
      final missing = MemoryIo(files: {'openapi.json': document, ...files});
      expect(
        await missing.run(['generate', 'openapi.json', '-o', 'out', '--check']),
        0,
      );
      expect(missing.writtenByCommand, isEmpty);
      final edited = MemoryIo(
        files: {'openapi.json': document, ...files, client: '// mine\n'},
      );
      expect(
        await edited.run(['generate', 'openapi.json', '-o', 'out', '--check']),
        0,
      );
    });

    test('prints warnings and notes on stderr, as generate does', () async {
      final io = MemoryIo(files: {'openapi.json': warned});
      expect(
        await io.run(['generate', 'openapi.json', '-o', 'out', '--check']),
        1,
      );
      expect(
        io.stderr,
        startsWith(
          '#/components/schemas/Name/not: warning: not is ignored: Dart has '
          'no type for what it leaves out\n',
        ),
      );
    });

    test('reads input and output from igata.yaml', () async {
      final io = MemoryIo(
        files: {
          'igata.yaml': 'input: openapi.json\noutput: out\n',
          'openapi.json': document,
          ...await generatedFiles(),
        },
      );
      expect(await io.run(['generate', '--check']), 0);
    });
  });

  group('init', () {
    final client = p.join('lib', 'api', 'client.dart');

    test('writes the runtime to lib/api', () async {
      final io = MemoryIo();
      expect(await io.run(['init']), 0);
      expect(io.writtenByCommand, {client: owned(clientTemplate)});
      expect(io.stdout, 'wrote $client\n');
      expect(io.stderr, '');
    });

    test('writes an adapter when asked', () async {
      final io = MemoryIo();
      expect(await io.run(['init', '-o', 'lib/net', '-a', 'dio']), 0);
      expect(io.writtenByCommand, {
        p.join('lib', 'net', 'client.dart'): owned(clientTemplate),
        p.join('lib', 'net', 'dio_fetch.dart'): owned(
          adapterTemplates['dio']!.$2,
        ),
      });
    });

    test('writes nothing where a file is there, and exits 73', () async {
      final io = MemoryIo(files: {client: '// mine\n'});
      expect(await io.run(['init', '-a', 'http']), 73);
      expect(io.stderr, '$client: already exists (use --force to overwrite)\n');
      expect(io.stdout, '');
      expect(io.writtenByCommand, isEmpty);
      expect(io.written[p.join(io.currentDirectory, client)], '// mine\n');
    });

    test('--force overwrites', () async {
      final io = MemoryIo(files: {client: '// mine\n'});
      expect(await io.run(['init', '--force']), 0);
      expect(
        io.written[p.join(io.currentDirectory, client)],
        owned(clientTemplate),
      );
    });

    test('an argument is a usage error', () async {
      final io = MemoryIo();
      expect(await io.run(['init', 'x', 'y']), 64);
      expect(io.stderr, startsWith('Unexpected argument: x\n\n'));
      expect(io.writtenByCommand, isEmpty);
    });

    test('a file that cannot be written exits 74', () async {
      final io = MemoryIo()..failingWrites.add(client);
      expect(await io.run(['init']), 74);
      expect(io.stderr, '$client: permission denied\n');
    });
  });
}

/// A [CliIo] whose files cannot be read for a reason the CLI does not
/// expect: an internal error.
final class BrokenIo implements CliIo {
  @override
  final StringBuffer out = StringBuffer();

  @override
  final StringBuffer err = StringBuffer();

  @override
  String get currentDirectory => '/work';

  @override
  Uint8List read(String path) => throw StateError('broken');

  @override
  bool exists(String path) => false;

  @override
  void write(String path, String text) {}
}
