/// What the operations library asks of the types it writes: whether a type
/// is declared in the models, whether a call can be made, what JSON a type
/// is read from, and whether content is read as a stream.
library;

import '../../ir/lowering/type_relations.dart';
import '../../ir/nominal_ir.dart';
import '../../ir/operations/operation_ir.dart';

/// Whether a type of [operations] is declared in the models.
bool usesModels(List<OperationIR> operations) {
  bool declared(DartType? type) => switch (type) {
    RefType() => true,
    ListType(:final item) => declared(item),
    StreamType(:final item, :final headers) =>
      declared(item) || headers.any((h) => declared(h.$2)),
    MapType(:final value) => declared(value),
    _ => false,
  };
  // A media type's value is read and written as what a typedef names; only
  // the type of the body or data names the typedef. A stream's part headers
  // are in its type, any other's are getters or fields of their own.
  bool media(List<MediaIR> media) => media.any(
    (m) =>
        declared(spelledOut(m.type)) ||
        m.type is! StreamType &&
            m.partHeaders.any((h) => declared(h.header.type)),
  );
  bool body(BodyIR? body) =>
      body != null && (declared(body.type) || media(body.media));
  return operations.any(
    (op) =>
        op.params.any((p) => declared(p.type)) ||
        body(op.body) ||
        op.responses.any(
          (r) =>
              declared(r.dataType) ||
              media(r.media) ||
              r.headers.any((h) => declared(h.type)),
        ),
  );
}

/// Whether a parameter or body of [operations] is required and
/// admits no value (`Never`), or a variant of a body or a field of a stream's
/// items, records of a value and its headers, admits none.
bool unmakeable(List<OperationIR> operations) => [
  for (final op in operations) ...[
    for (final p in op.params)
      if (p.required) p.type,
    if (op.body case final body? when body.required) body.type,
    for (final v in op.body?.variants ?? const <VariantDecl>[]) v.type,
    for (final h in op.body?.partHeaders ?? const <PartHeaderIR>[])
      if (h.required) h.fieldType,
    for (final m in [
      ...?op.body?.media,
      for (final r in op.responses) ...r.media,
    ])
      if (m.type case StreamType(:final item, :final headers)
          when headers.isNotEmpty) ...[
        item!,
        for (final (_, type) in headers) type,
      ],
  ],
].any((type) => type.isNever);

/// [type] with its aliases resolved, and a class that holds a value as that
/// value's type, whose JSON it is.
DartType resolved(DartType type) {
  var t = type;
  while (true) {
    switch (t) {
      case RefType(decl: AliasDecl(:final target)):
        t = target;
      case RefType(decl: HolderDecl(:final value)):
        t = value;
      default:
        return t;
    }
  }
}

/// Whether a response's content of [media] is read as a stream.
bool streamed(MediaIR media) => media.type is StreamType;
