// The CLI in memory: arguments, config, files, streams and exit codes.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:igata/igata.dart';
import 'package:igata/src/config/config.dart';
import 'package:igata/src/templates/templates.dart';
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

const nullable = r'''
{
  "openapi": "3.1.0",
  "info": { "title": "Pets", "version": "1" },
  "paths": {},
  "components": {
    "schemas": {
      "Pet": { "type": "object", "properties": { "nick": { "type": ["string", "null"] } } }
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

const generated = [
  'out/api.dart',
  'out/models.igata.dart',
  'out/operations.igata.dart',
  'out/client.dart',
];

/// [source] as a file the project owns is written: after the line naming
/// igata and, unless [omitVersion], its version.
String owned(String source, {bool omitVersion = false}) =>
    '// Written by igata${omitVersion ? '' : ' $packageVersion'}. '
    'This file is yours to edit.\n$source';

void main() {
  group('igata', () {
    test('--version prints the version on stdout', () async {
      final io = MemoryIo();
      expect(await io.run(['--version']), 0);
      expect(io.stdout, 'igata $packageVersion\n');
      expect(io.stderr, '');
    });

    test('--json --version prints it as JSON', () async {
      final io = MemoryIo();
      expect(await io.run(['--json', '--version']), 0);
      expect(jsonDecode(io.stdout), {'ok': true, 'version': packageVersion});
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
        for (final command in ['generate', 'check', 'init']) {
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
      expect(io.writtenByCommand['out/client.dart'], owned(clientTemplate));
      expect(io.stdout, [for (final path in generated) 'wrote $path\n'].join());
      expect(io.stderr, '');
    });

    test('- reads the document from stdin', () async {
      final fromFile = MemoryIo(files: {'openapi.json': document});
      expect(await fromFile.run(['generate', 'openapi.json', '-o', 'out']), 0);
      final io = MemoryIo(stdin: utf8.encode(document));
      expect(await io.run(['generate', '-', '-o', 'out']), 0);
      expect(io.writtenByCommand, fromFile.writtenByCommand);
      expect(io.stdout, [for (final path in generated) 'wrote $path\n'].join());
      expect(io.stderr, '');
    });

    test('a document from stdin cannot refer to another file', () async {
      final io = MemoryIo(
        files: {'common.json': '{"type": "string"}'},
        stdin: utf8.encode(referencing),
      );
      expect(await io.run(['generate', '-', '-o', 'out']), 65);
      expect(
        io.stderr,
        '#/components/schemas/User: cannot read common.json: the document '
        'read from stdin has no location\n',
      );
      expect(io.writtenByCommand, isEmpty);
    });

    test('stdin that is not UTF-8 exits 78, named stdin', () async {
      final io = MemoryIo(stdin: [0xFF]);
      expect(await io.run(['generate', '-', '-o', 'out']), 78);
      expect(io.stderr, 'stdin: not valid UTF-8\n');
      expect(io.writtenByCommand, isEmpty);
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

    test('--omit-version leaves the version out of it', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(
        await io.run([
          'generate',
          'openapi.json',
          '-o',
          'out',
          '--omit-version',
        ]),
        0,
      );
      for (final path in generated.take(3)) {
        expect(
          io.writtenByCommand[path],
          startsWith('// Generated by igata. Do not edit.\n'),
        );
      }
      expect(
        io.writtenByCommand['out/client.dart'],
        owned(clientTemplate, omitVersion: true),
      );
    });

    test('omit_version in igata.yaml, and --no-omit-version over it', () async {
      MemoryIo io() => MemoryIo(
        files: {
          'igata.yaml':
              'input: openapi.json\noutput: out\nomit_version: true\n',
          'openapi.json': document,
        },
      );
      final omitted = io();
      expect(await omitted.run(['generate']), 0);
      expect(
        omitted.writtenByCommand['out/api.dart'],
        startsWith('// Generated by igata. Do not edit.\n'),
      );
      final named = io();
      expect(await named.run(['generate', '--no-omit-version']), 0);
      expect(
        named.writtenByCommand['out/api.dart'],
        startsWith('// Generated by igata $packageVersion. Do not edit.\n'),
      );
    });

    test('keeps the runtime that is there', () async {
      final io = MemoryIo(
        files: {'openapi.json': document, 'out/client.dart': '// mine\n'},
      );
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 0);
      expect(io.writtenByCommand.keys, generated.take(3));
      expect(io.written['/work/out/client.dart'], '// mine\n');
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
        io.writtenByCommand['out/api.dart'],
        contains("export 'package:app/client.dart';"),
      );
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

    test('colours warnings yellow, notes cyan and errors red', () async {
      final io = MemoryIo(files: {'openapi.json': warned}, useAnsi: true);
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 0);
      expect(
        io.stderr,
        '\x1B[33m#/components/schemas/Name/not: warning: not is ignored: Dart '
        'has no type for what it leaves out\x1B[0m\n'
        '\x1B[36m#/components/schemas/Pair: info: a list whose items differ by '
        'position is List<Object?> where its length varies\x1B[0m\n',
      );
      final missing = MemoryIo(useAnsi: true);
      expect(await missing.run(['generate', 'nope.json', '-o', 'out']), 78);
      expect(
        missing.stderr,
        '\x1B[31mnope.json: no such file or directory\x1B[0m\n',
      );
    });

    test('--json prints the result as JSON, and nothing on stderr', () async {
      final io = MemoryIo(files: {'openapi.json': warned});
      expect(
        await io.run(['--json', 'generate', 'openapi.json', '-o', 'out']),
        0,
      );
      expect(jsonDecode(io.stdout), {
        'ok': true,
        'written': generated,
        'warnings': [
          {
            'at': '#/components/schemas/Name/not',
            'message':
                'not is ignored: Dart has no type for what it leaves out',
          },
        ],
        'infos': [
          {
            'at': '#/components/schemas/Pair',
            'message':
                'a list whose items differ by position is List<Object?> where '
                'its length varies',
          },
        ],
      });
      expect(io.stderr, '');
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
            'api/igata.yaml': 'input: openapi.json\noutput: out\n',
            'api/openapi.json': document,
          },
        );
        expect(await io.run(['generate', '-c', 'api/igata.yaml']), 0);
        expect(io.writtenByCommand.keys, [
          for (final path in generated) 'api/$path',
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
        io.writtenByCommand['out/operations.igata.dart'],
        contains('typedef CoreSchema = CoreOperationBase<Object?>;'),
      );
    });

    test('a command-line flag wins over igata.yaml', () async {
      final io = MemoryIo(
        files: {
          'igata.yaml': 'input: openapi.json\noutput: out\nomittable: true\n',
          'openapi.json': nullable,
        },
      );
      expect(await io.run(['generate', '--no-omittable']), 0);
      final models = io.writtenByCommand['out/models.igata.dart'];
      expect(models, contains('final String? nick;'));
      expect(models, isNot(contains('final Omittable<String?> nick;')));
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
        io.writtenByCommand['out/operations.igata.dart'],
        contains('typedef AuthSchema = AuthOperationBase<Object?>;'),
      );
    });

    test('naming in igata.yaml, and --naming over it', () async {
      MemoryIo io() => MemoryIo(
        files: {
          'igata.yaml':
              'input: openapi.json\noutput: out\n'
              'naming: method-path\n',
          'openapi.json': document,
        },
      );
      final byPath = io();
      expect(await byPath.run(['generate']), 0);
      final operations = byPath.writtenByCommand['out/operations.igata.dart'];
      expect(operations, contains('GetPetsOperation'));
      expect(operations, isNot(contains('ListPetsOperation')));
      final byId = io();
      expect(await byId.run(['generate', '--naming', 'operation-id']), 0);
      expect(
        byId.writtenByCommand['out/operations.igata.dart'],
        contains('ListPetsOperation'),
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

    test('an input that is not there exits 78', () async {
      final io = MemoryIo();
      expect(await io.run(['generate', 'nope.json', '-o', 'out']), 78);
      expect(io.stderr, 'nope.json: no such file or directory\n');
      expect(io.stdout, '');
      expect(io.writtenByCommand, isEmpty);
    });

    test('--json prints an error as JSON, and on stderr', () async {
      final io = MemoryIo();
      expect(
        await io.run(['--json', 'generate', 'nope.json', '-o', 'out']),
        78,
      );
      expect(jsonDecode(io.stdout), {
        'ok': false,
        'error': {'at': 'nope.json', 'message': 'no such file or directory'},
        'exitCode': 78,
      });
      expect(io.stderr, 'nope.json: no such file or directory\n');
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
        'serializer, naming, name, client, loose_nullable, binary_format, '
        'omittable, omit_version)\n',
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
      final naming = MemoryIo(files: {'igata.yaml': 'naming: name\n'});
      expect(await naming.run(['generate']), 78);
      expect(
        naming.stderr,
        'igata.yaml:1:9: naming must be one of operation-id, method-path, '
        'not name\n',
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
      final io = MemoryIo(files: {'openapi.json': document})
        ..failingWrites.add('out/models.igata.dart');
      expect(await io.run(['generate', 'openapi.json', '-o', 'out']), 74);
      expect(io.stderr, 'out/models.igata.dart: permission denied\n');
    });
  });

  group('check', () {
    test('passes where generate has written the output', () async {
      final first = MemoryIo(files: {'openapi.json': document});
      await first.run(['generate', 'openapi.json', '-o', 'out']);
      final io = MemoryIo(
        files: {'openapi.json': document, ...first.writtenByCommand},
      );
      expect(await io.run(['check', 'openapi.json', '-o', 'out']), 0);
      expect(io.stdout, '');
      expect(io.stderr, '');
      expect(io.writtenByCommand, isEmpty);
    });

    test('exits 1 for each file generate would change, writing none', () async {
      final first = MemoryIo(files: {'openapi.json': document});
      await first.run(['generate', 'openapi.json', '-o', 'out']);
      final io = MemoryIo(
        files: {
          'openapi.json': document,
          ...first.writtenByCommand,
          'out/models.igata.dart': '// old\n',
        },
      );
      expect(await io.run(['check', 'openapi.json', '-o', 'out']), 1);
      expect(
        io.stderr,
        'out/models.igata.dart: out of date; run igata generate\n',
      );
      expect(io.stdout, '');
      expect(io.writtenByCommand, isEmpty);
    });

    test('- reads the document from stdin', () async {
      final first = MemoryIo(files: {'openapi.json': document});
      await first.run(['generate', 'openapi.json', '-o', 'out']);
      final io = MemoryIo(
        files: first.writtenByCommand,
        stdin: utf8.encode(document),
      );
      expect(await io.run(['check', '-', '-o', 'out']), 0);
      expect(io.stderr, '');
    });

    test('a file that is not UTF-8 is out of date', () async {
      final first = MemoryIo(files: {'openapi.json': document});
      await first.run(['generate', 'openapi.json', '-o', 'out']);
      final io = MemoryIo(
        files: {'openapi.json': document, ...first.writtenByCommand}
          ..remove('out/models.igata.dart'),
        bytes: {
          'out/models.igata.dart': [0xFF],
        },
      );
      expect(await io.run(['check', 'openapi.json', '-o', 'out']), 1);
      expect(
        io.stderr,
        'out/models.igata.dart: out of date; run igata generate\n',
      );
    });

    test('a file that is not there is out of date, the runtime too', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(await io.run(['check', 'openapi.json', '-o', 'out']), 1);
      expect(
        io.stderr,
        [
          for (final path in generated)
            '$path: out of date; run igata generate\n',
        ].join(),
      );
      expect(io.writtenByCommand, isEmpty);
    });

    test('--json prints the result as JSON, and the files on stderr', () async {
      final io = MemoryIo(files: {'openapi.json': document});
      expect(await io.run(['--json', 'check', 'openapi.json', '-o', 'out']), 1);
      expect(jsonDecode(io.stdout), {
        'ok': false,
        'outOfDate': generated,
        'warnings': <Object?>[],
        'infos': <Object?>[],
      });
      expect(
        io.stderr,
        [
          for (final path in generated)
            '$path: out of date; run igata generate\n',
        ].join(),
      );
    });
  });

  group('init', () {
    test('writes the runtime to lib/api', () async {
      final io = MemoryIo();
      expect(await io.run(['init']), 0);
      expect(io.writtenByCommand, {
        'lib/api/client.dart': owned(clientTemplate),
      });
      expect(io.stdout, 'wrote lib/api/client.dart\n');
      expect(io.stderr, '');
    });

    test('writes an adapter and igata.yaml when asked', () async {
      final io = MemoryIo();
      expect(
        await io.run(['init', '-o', 'lib/net', '-a', 'dio', '--config']),
        0,
      );
      expect(io.writtenByCommand, {
        'lib/net/client.dart': owned(clientTemplate),
        'lib/net/dio_fetch.dart': owned(adapterTemplates['dio']!.$2),
        'igata.yaml': configTemplate(output: 'lib/net'),
      });
    });

    test('--omit-version leaves the version out of the first lines', () async {
      final io = MemoryIo();
      expect(await io.run(['init', '-a', 'http', '--omit-version']), 0);
      expect(io.writtenByCommand, {
        'lib/api/client.dart': owned(clientTemplate, omitVersion: true),
        'lib/api/http_fetch.dart': owned(
          adapterTemplates['http']!.$2,
          omitVersion: true,
        ),
      });
    });

    test('writes nothing where a file is there, and exits 73', () async {
      final io = MemoryIo(files: {'lib/api/client.dart': '// mine\n'});
      expect(await io.run(['init', '-a', 'http']), 73);
      expect(
        io.stderr,
        'lib/api/client.dart: already exists (use --force to overwrite)\n',
      );
      expect(io.stdout, '');
      expect(io.writtenByCommand, isEmpty);
      expect(io.written['/work/lib/api/client.dart'], '// mine\n');
    });

    test('--force overwrites', () async {
      final io = MemoryIo(files: {'lib/api/client.dart': '// mine\n'});
      expect(await io.run(['init', '--force']), 0);
      expect(io.written['/work/lib/api/client.dart'], owned(clientTemplate));
    });

    test('--json prints the files written as JSON', () async {
      final io = MemoryIo();
      expect(await io.run(['--json', 'init']), 0);
      expect(jsonDecode(io.stdout), {
        'ok': true,
        'written': ['lib/api/client.dart'],
      });
      expect(io.stderr, '');
    });

    test('an argument is a usage error', () async {
      final io = MemoryIo();
      expect(await io.run(['init', 'x']), 64);
      expect(io.stderr, startsWith('Unexpected argument: x\n\n'));
      expect(io.writtenByCommand, isEmpty);
    });

    test('a file that cannot be written exits 74', () async {
      final io = MemoryIo()..failingWrites.add('lib/api/client.dart');
      expect(await io.run(['init']), 74);
      expect(io.stderr, 'lib/api/client.dart: permission denied\n');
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
  bool get useAnsi => false;

  @override
  Uint8List read(String path) => throw StateError('broken');

  @override
  Future<Uint8List> readStdin() => throw StateError('broken');

  @override
  bool exists(String path) => false;

  @override
  void write(String path, String text) {}
}
