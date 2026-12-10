import 'dart:io';

import 'package:test/test.dart';

import '../tool/embed_templates.dart';

void main() {
  test('templates.dart embeds the runtime and the adapters as they are', () {
    final runtime = File(runtimePath).readAsStringSync();
    final adapters = {
      for (final entry in adapterPaths.entries)
        entry.key: File(entry.value).readAsStringSync(),
    };
    expect(
      File(templatesPath).readAsStringSync(),
      renderTemplates(runtime, adapters),
      reason: 'run dart run tool/embed_templates.dart',
    );
  });

  test('the adapters are analyzed against the runtime as it is', () {
    expect(
      File(runtimeCopyPath).readAsStringSync(),
      File(runtimePath).readAsStringSync(),
      reason: 'run dart run tool/embed_templates.dart',
    );
  });
}
