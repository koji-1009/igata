/// An operation's sealed result: a variant per documented status, the
/// others' supertype, and `dataOrThrow` / `dataOrNull`.
library;

import '../../ir/nominal_ir.dart';
import '../../ir/operations/operation_ir.dart';
import '../code_writer.dart';
import '../codec.dart';
import 'responses.dart';

/// The type of `dataOrThrow`; the type of `dataOrNull`, or `null` where the
/// result has none (`dataOrThrow` is `void`, `Never` or `Null`, or a typedef
/// of `Never` or `Null`); and whether
/// `dataOrThrow` is `void`.
(String, String?, bool) dataOrThrowType(Codec codec, OperationIR op) {
  final success = [
    for (final r in op.responses)
      if (r.isSuccess) r,
  ];
  if (success.isEmpty) return ('Never', null, false);
  final types = [
    for (final r in success)
      if (r.dataType != null) r.dataType!,
  ];
  if (types.isEmpty) return ('void', null, true);
  final first = types.first;
  final same = types.every((t) => t == first);
  final someEmpty = types.length < success.length;
  if (!same) return ('Object?', 'Object?', false);
  final type = codec.typeName(someEmpty ? first.asNullable : first);
  if (first.throughAliases is NeverType) return (type, null, false);
  return (type, codec.typeName(first.asNullable), false);
}

/// Writes `when` of [op]'s result: a required function per variant, in
/// their order, `on` and the status, then `onUnexpected`; each takes the
/// variant's data where it has data.
void _writeWhen(CodeWriter w, Codec codec, OperationIR op) {
  // Each variant: its class, its function's name, and its data's type.
  final variants = [
    for (final resp in op.responses)
      (
        resp.variant,
        'on${resp.status == 'default' ? 'Default' : resp.status.toUpperCase()}',
        resp.dataType,
      ),
    if (op.unexpectedName.isNotEmpty) (op.unexpectedName, 'onUnexpected', null),
  ];
  w
    ..line()
    ..line(
      "/// Calls the function of the result's variant, with its data where",
    )
    ..line('/// it has data, and returns what it returns.')
    ..block('IgataTResult when<IgataTResult>({', () {
      for (final (_, name, data) in variants) {
        final parameter = data == null ? '' : '${codec.typeName(data)} data';
        w.line('required IgataTResult Function($parameter) $name,');
      }
    }, '}) => switch (this) {');
  w.indent(() {
    for (final (variant, name, data) in variants) {
      w.line(
        data == null
            ? '$variant() => $name(),'
            : 'final $variant result => $name(result.data),',
      );
    }
  });
  w.line('};');
}

/// The parts [p] is a header of, for its documentation.
String _partOf(PartHeaderIR p) => switch ((p.property, p.position)) {
  (final property?, _) => 'the parts named `$property`',
  (_, final position?) => 'the part at $position',
  _ => 'each part past `prefixEncoding`',
};

/// Writes [op]'s result: the sealed class, the others' class, a variant
/// per documented status, and the unexpected one.
void writeResult(CodeWriter w, Codec codec, OperationIR op) {
  final r = op.resultName;
  final other = op.otherName;
  final (dataType, orNull, isVoid) = dataOrThrowType(codec, op);
  final success = [
    for (final resp in op.responses)
      if (resp.isSuccess) resp,
  ];
  final throws = 'throw IgataStatusException<$other>(other)';
  // The arm of a documented 2xx variant: its data. A pattern variable of
  // `Null` would be `dynamic`, and one of `Never` would make the switch
  // dead code.
  String arm(ResponseIR s) {
    final data = s.dataType;
    if (data == null) return '${s.variant}() => null,';
    final resolved = data.throughAliases;
    if (resolved is! NeverType) return '${s.variant}(:final data) => data,';
    if (resolved.nullable) return '${s.variant}() => null,';
    return 'final ${s.variant} result => result.data,';
  }

  final implemented = orNull == null
      ? 'IgataResult<$dataType>'
      : 'IgataDataResult<$dataType>';
  w
    ..line('/// The result of [${op.className}]: one variant per documented')
    ..line('/// status.')
    ..block('sealed class $r implements $implemented {', () {
      w
        ..line('const $r(this.response);')
        ..line()
        ..line('@override')
        ..line('final IgataRawResponse response;')
        ..line()
        ..line('@override')
        ..line('int get status => response.statusCode;')
        ..line()
        ..line('/// The data of a documented 2xx response; throws')
        ..line('/// [IgataStatusException] of [$other] for any other.')
        ..line('@override');
      if (isVoid) {
        w.block('void get dataOrThrow {', () {
          w.line('if (this case final $other other) $throws;');
        });
      } else {
        w.block('$dataType get dataOrThrow => switch (this) {', () {
          success.map(arm).forEach(w.line);
          w.line('final $other other => $throws,');
        }, '};');
      }
      if (orNull != null) {
        w
          ..line()
          ..line('@override')
          ..block('$orNull get dataOrNull => switch (this) {', () {
            success.map(arm).forEach(w.line);
            w.line('$other() => null,');
          }, '};');
      }
      _writeWhen(w, codec, op);
    });
  w
    ..line()
    ..line('/// Every variant of [$r] but the documented 2xx ones: those')
    ..line('/// `dataOrThrow` throws for.')
    ..block('sealed class $other extends $r implements IgataOtherResult {', () {
      w.line('const $other(super.response);');
    });
  for (final resp in op.responses) {
    w
      ..line()
      ..doc(resp.doc, [
        '`${resp.status == 'default' ? 'default' : resp.status}`',
      ])
      ..block('final class ${resp.variant} extends '
          '${resp.isSuccess ? r : other} {', () {
        final data = resp.dataType;
        if (data == null) {
          w.line('const ${resp.variant}(super.response);');
        } else {
          w
            ..line('const ${resp.variant}(super.response, this.data);')
            ..line()
            ..line('/// The content.')
            ..line('final ${codec.typeName(data)} data;');
        }
        for (final h in resp.headers) {
          final type = codec.typeName(h.required ? h.type : h.type.asNullable);
          final read = h.required ? 'igataRequiredHeader' : 'igataHeader';
          w
            ..line()
            ..doc(h.doc, ['`${h.header}`'])
            ..deprecated(h.doc)
            ..line(
              '$type get ${h.name} => '
              '$read<${codec.typeName(h.type)}>(response, '
              '${dartString(h.header)}, (text) => ${readHeader(codec, h)});',
            );
        }
        // The headers of its multipart body's parts, but a stream's.
        for (final m in resp.media) {
          if (m.type is StreamType) continue;
          for (final p in m.partHeaders) {
            final h = p.header;
            final value = codec.typeName(h.type);
            final String read;
            final String where;
            if (p.each) {
              read = h.required
                  ? 'igataRequiredPartHeaderList'
                  : 'igataPartHeaderList';
              where = p.property != null
                  ? ', part: ${dartString(p.property!)}'
                  : ', from: ${m.prefixTypes!.length}';
            } else {
              read = 'igataPartHeader';
              where = [
                if (p.property case final property?)
                  ', part: ${dartString(property)}'
                else
                  ', position: ${p.position}',
                if (h.required) ', required: true',
              ].join();
            }
            w
              ..line()
              ..doc(h.doc, ['`${h.header}` of ${_partOf(p)}'])
              ..deprecated(h.doc)
              ..line(
                '${codec.typeName(p.getterType)} get ${p.name} => '
                '$read<$value>(response, ${dartString(m.mediaType)}, '
                '${dartString(h.header)}, (text) => ${readHeader(codec, h)}'
                '$where);',
              );
          }
        }
        w
          ..line()
          ..line('@override')
          ..line(
            "String toString() => '${dartStringBody(resp.variant)}(\$status)';",
          );
      });
  }
  if (op.unexpectedName.isNotEmpty) {
    w.line();
    if (!op.hasDefault) {
      w.line('/// A status the API description does not document.');
    }
    final bodiless = op.unexpectedBodiless;
    if (bodiless.isNotEmpty) {
      final codes = bodiless.length == 1
          ? '${bodiless.single}'
          : '${bodiless.take(bodiless.length - 1).join(', ')} or '
                '${bodiless.last}';
      if (!op.hasDefault) w.line('///');
      w
        ..line('/// A $codes status, which HTTP sends without the content the')
        ..line('/// API description documents for it.');
    }
    w.block('final class ${op.unexpectedName} extends $other {', () {
      w
        ..line('const ${op.unexpectedName}(super.response);')
        ..line()
        ..line('@override')
        ..line(
          "String toString() => '${dartStringBody(op.unexpectedName)}(\$status)';",
        );
    });
  }
}
