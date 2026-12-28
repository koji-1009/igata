// Specification runner.
//
// test/spec/<name>/: input.json or input.yaml → expected.dart, the outline of
// the generated API (test/support/outline.dart), and expected.warn, one warning
// per line as `location: message`, and expected.info, one note per line the
// same way (absent means none), generated with the options in options.json
// (absent means none). Each input is generated twice to check determinism.
// Each schema is given an operation that uses it (readSpec), which the
// outline leaves out.
//
// test/errors/<name>/: input.json or input.yaml → the CLI's stderr
// (expected.err, paths written with /) and exit code (expected.code).
//
// Expectations are written by hand and never rewritten by the runner.
import 'dart:io';

import 'package:igata/src/generate.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/cases.dart';
import 'support/memory_io.dart';
import 'support/outline.dart';

void main() {
  group('spec', () {
    for (final dir in cases('spec')) {
      test(p.basename(dir), () {
        final (input, text) = readSpec(dir);
        final options = readOptions(dir);
        String read(Uri url) => File.fromUri(url).readAsStringSync();
        final url = p.toUri(p.join(dir, input));
        final model = buildModel(text, url: url, read: read, options: options);
        expect(
          outline(
            ApiModel(
              model.decls,
              [
                for (final op in model.operations)
                  if (!op.path.startsWith(usingPath)) op,
              ],
              model.servers,
              model.diagnostics,
              nullable: model.nullable,
            ),
          ),
          File(p.join(dir, 'expected.dart')).readAsStringSync(),
          reason: 'expected.dart',
        );
        expect(
          [
            for (final w in model.diagnostics.warnings)
              '${w.at}: ${w.message}\n',
          ].join(),
          readOrEmpty(p.join(dir, 'expected.warn')),
          reason: 'expected.warn',
        );
        expect(
          [for (final i in model.diagnostics.infos) '${i.at}: ${i.message}\n']
              .join(),
          readOrEmpty(p.join(dir, 'expected.info')),
          reason: 'expected.info',
        );
        final once = generate(text, url: url, read: read, options: options);
        final twice = generate(text, url: url, read: read, options: options);
        expect(twice.files, once.files, reason: 'output is not deterministic');
      });
    }
  });

  group('errors', () {
    for (final dir in cases('errors')) {
      test(p.basename(dir), () async {
        final (input, _) = readInput(dir);
        final io = MemoryIo.fromDirectory(dir);
        final code = await io.run(['generate', input, '-o', 'out']);
        expect(
          io.stderr.replaceAll(p.separator, '/'),
          File(p.join(dir, 'expected.err')).readAsStringSync(),
          reason: 'expected.err',
        );
        expect(
          '$code',
          File(p.join(dir, 'expected.code')).readAsStringSync().trim(),
          reason: 'exit code',
        );
        expect(io.stdout, '', reason: 'stdout is not empty');
        expect(io.writtenByCommand, isEmpty, reason: 'files were written');
      });
    }
  });
}

String readOrEmpty(String path) {
  final file = File(path);
  return file.existsSync() ? file.readAsStringSync() : '';
}
