// Static typing: the generated code as a user's code sees it.
//
// test/typing/<name>/: input.json (and options.json) is generated into
// lib/<name>/ of a package of language version 3.13 with the recommended
// lints and strict analysis, next to positive.dart, which has no diagnostics,
// and negative.dart, which has exactly the diagnostics its lines name with
// `// expect_error: <code>`. test/spec/<name>/ whose serializer is plain is
// generated into lib/spec/<name>/ of the same package, with no diagnostics.
// The runtime is lib/client.dart.
import 'dart:convert';
import 'dart:io';

import 'package:igata/igata.dart';
import 'package:igata/src/templates/templates.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/cases.dart' as spec;
import 'support/package.dart';

const pubspec = '''
name: typing_check
publish_to: none
environment:
  sdk: ^3.13.0
dev_dependencies:
  lints: any
''';

void main() {
  final cases = [
    for (final dir in Directory(p.join('test', 'typing')).listSync())
      if (dir is Directory) p.basename(dir.path),
  ]..sort();
  // The others are analyzed where their library's code is built
  // (roundtrip_test.dart).
  final specCases = [
    for (final dir in spec.cases('spec'))
      if (spec.readOptions(dir).serializer == Serializer.plain) dir,
  ];
  late Directory package;
  late List<Reported> reported;

  setUpAll(() {
    package = tempPackage('igata_typing_', pubspec);
    write(package, p.join('lib', 'client.dart'), clientTemplate);
    for (final name in cases) {
      final dir = p.join('test', 'typing', name);
      final options = File(p.join(dir, 'options.json'));
      final json = options.existsSync()
          ? jsonDecode(options.readAsStringSync()) as Map<String, Object?>
          : const <String, Object?>{};
      final input = File(p.join(dir, 'input.json'));
      final result = generate(
        input.readAsStringSync(),
        url: p.toUri(input.absolute.path),
        options: GenerateOptions(
          name: json['name'] as String? ?? 'Api',
          client: '../client.dart',
          version: 'test',
        ),
      );
      writeGenerated(package, p.join('lib', name), result.files);
      for (final file in ['positive.dart', 'negative.dart']) {
        write(
          package,
          p.join('lib', name, file),
          File(p.join(dir, file)).readAsStringSync(),
        );
      }
    }
    for (final dir in specCases) {
      final (input, text) = spec.readInput(dir);
      final options = spec.readOptions(dir);
      final result = generate(
        text,
        url: p.toUri(p.join(dir, input)),
        read: (url) => File.fromUri(url).readAsStringSync(),
        options: GenerateOptions(
          serializer: options.serializer,
          name: options.name,
          client: '../../client.dart',
          looseNullable: options.looseNullable,
          binaryFormat: options.binaryFormat,
          onlyUsed: options.onlyUsed,
          version: options.version,
        ),
      );
      writeGenerated(
        package,
        p.join('lib', 'spec', p.basename(dir)),
        result.files,
      );
    }
    run(['pub', 'get', '--offline'], package.path);
    reported = analyze(package.path);
  });

  tearDownAll(() => package.deleteSync(recursive: true));

  test('the runtime has no diagnostics', () {
    final runtime = p.join('lib', 'client.dart');
    expect(shown(package, reportedIn(reported, runtime)), '');
  });

  test('nothing else has diagnostics', () {
    expect(
      shown(package, [
        for (final r in reported)
          if (!p.isWithin(p.join(package.path, 'lib'), r.file)) r,
      ]),
      '',
    );
  });

  for (final name in cases) {
    group(name, () {
      test('the generated code and positive.dart have no diagnostics', () {
        expect(
          shown(package, [
            for (final r in reported)
              if (p.isWithin(p.join(package.path, 'lib', name), r.file) &&
                  p.basename(r.file) != 'negative.dart')
                r,
          ]),
          '',
        );
      });

      test('negative.dart has the diagnostics its lines name', () {
        final expected = <String>[];
        final negative = p.join('lib', name, 'negative.dart');
        final lines = File(p.join('test', 'typing', name, 'negative.dart'))
            .readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final match = RegExp(r'// expect_error: (\w+)$').firstMatch(lines[i]);
          if (match != null) expected.add('${i + 1}: ${match[1]}');
        }
        expect(expected, isNotEmpty);
        expect([
          for (final r in reportedIn(reported, negative))
            '${r.line}: ${r.code}',
        ], unorderedEquals(expected));
      });
    });
  }

  group('spec', () {
    for (final dir in specCases) {
      final name = p.basename(dir);
      test(name, () {
        expect(
          shown(package, [
            for (final r in reported)
              if (p.isWithin(p.join(package.path, 'lib', 'spec', name), r.file))
                r,
          ]),
          '',
        );
      });
    }
  });

  test('the adapters have no diagnostics, and send what they are given', () {
    final dir = p.join('test_fixtures', 'adapters');
    run(['pub', 'get'], dir);
    expect(analyze(dir), isEmpty);
    run(['test'], dir);
  });
}
