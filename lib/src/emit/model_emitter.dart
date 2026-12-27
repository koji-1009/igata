/// The models as Dart: classes, enums, sealed unions and typedefs, with
/// their own JSON codec. Under freezed the classes are freezed's, which
/// gives them `==`, `hashCode`, `copyWith` and `toString`; under equatable
/// they mix in `Equatable`, which gives `==`, `hashCode` and `toString` by
/// their `props`; the rest is the same. Each kind of declaration is written
/// by its library under `models/`.
library;

import '../ir/nominal_ir.dart';
import '../options.dart';
import 'code_writer.dart';
import 'codec.dart';
import 'models/classes.dart';
import 'models/enums.dart';
import 'models/holders.dart';
import 'models/tuples.dart';
import 'models/unions.dart';

/// The models library's source, [fileName] in the output directory, where
/// [clientImport] is the runtime's URI.
String emitModels(
  List<Decl> decls, {
  required List<String> header,
  required String fileName,
  required String clientImport,
  Serializer serializer = Serializer.plain,
}) {
  final codec = Codec(inModels: true)
    ..use('_deepEquals')
    ..use('_deepHash');
  final body = CodeWriter();
  _omittable(body);
  for (final decl in decls) {
    body.line();
    switch (decl) {
      case ClassDecl():
        writeClass(body, codec, decl, serializer);
      case EnumDecl():
        writeEnum(body, codec, decl);
      case UnionDecl():
        writeUnion(body, codec, decl, serializer);
      case AliasDecl():
        body
          ..doc(decl.doc)
          ..line('typedef ${decl.name} = ${codec.typeName(decl.target)};');
      case HolderDecl():
        writeHolder(body, codec, decl, serializer);
      case TupleDecl():
        writeTuple(body, codec, decl, serializer);
    }
  }
  codec.writeHelpers(body);
  final out = CodeWriter();
  header.forEach(out.line);
  final stem = fileName.substring(0, fileName.length - '.dart'.length);
  // The serializer's code is for the classes only: none without one.
  final classes = decls.any(
    (d) => switch (d) {
      ClassDecl() || HolderDecl() || TupleDecl() => true,
      UnionDecl(:final variants) => variants.any((v) => !v.direct),
      _ => false,
    },
  );
  // Each import by its URI, `package:` ones before relative ones.
  final imports = [
    if (serializer == Serializer.equatable && classes)
      ('package:equatable/equatable.dart', ''),
    if (codec.runtimeTypes.isNotEmpty)
      (
        clientImport,
        ' show ${(codec.runtimeTypes.toList()..sort()).join(', ')}',
      ),
  ];
  int rank(String uri) => uri.startsWith('package:') ? 0 : 1;
  imports.sort(
    (a, b) => rank(a.$1) != rank(b.$1)
        ? rank(a.$1) - rank(b.$1)
        : a.$1.compareTo(b.$1),
  );
  // A multipart response's bytes.
  if (codec.usesBytes) {
    out
      ..line()
      ..line("import 'dart:typed_data';");
  }
  if (imports.isNotEmpty) out.line();
  for (final (uri, show) in imports) {
    out.line('import ${dartString(uri)}$show;');
  }
  if (serializer == Serializer.freezed && classes) {
    out
      ..line()
      ..line("import 'package:freezed_annotation/freezed_annotation.dart';")
      ..line()
      ..line("part '$stem.freezed.dart';");
  }
  return (out..append(body)).toString();
}

void _omittable(CodeWriter w) {
  w
    ..line()
    ..line(
      '/// A property that may be left out: [IgataOmitted], or [IgataPresent] with',
    )
    ..line('/// its value, which may be `null`.')
    ..block('sealed class IgataOmittable<IgataT> {', () {
      w
        ..line('const IgataOmittable();')
        ..line()
        ..line('/// The value; `null` where the property is left out, too.')
        ..line('IgataT? get valueOrNull => switch (this) {')
        ..line('  IgataPresent(:final value) => value,')
        ..line('  IgataOmitted() => null,')
        ..line('};');
    })
    ..line()
    ..line('/// A property left out.')
    ..block(
      'final class IgataOmitted<IgataT> extends IgataOmittable<IgataT> {',
      () {
        w
          ..line('/// The property left out.')
          ..line('const IgataOmitted();')
          ..line()
          ..line('@override')
          ..line('bool operator ==(Object other) => other is IgataOmitted;')
          ..line()
          ..line('@override')
          ..line('int get hashCode => 0;')
          ..line()
          ..line('@override')
          ..line("String toString() => 'IgataOmitted()';");
      },
    )
    ..line()
    ..line('/// A property present, with its value.')
    ..block(
      'final class IgataPresent<IgataT> extends IgataOmittable<IgataT> {',
      () {
        w
          ..line('/// The property with [value].')
          ..line('const IgataPresent(this.value);')
          ..line()
          ..line('/// The value.')
          ..line('final IgataT value;')
          ..line()
          ..line('@override')
          ..line('bool operator ==(Object other) =>')
          ..line(
            '    other is IgataPresent && _deepEquals(value, other.value);',
          )
          ..line()
          ..line('@override')
          ..line('int get hashCode => _deepHash(value);')
          ..line()
          ..line('@override')
          ..line(r"String toString() => 'IgataPresent($value)';");
      },
    );
}
