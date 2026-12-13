/// What the operations library asks of the types it writes: typedefs seen
/// through, whether a type is declared in the models, whether a call can
/// be made, and whether content is read as a stream.
library;

import '../../ir/nominal_ir.dart';
import '../../ir/operations.dart';

/// Whether a type of [operations] is declared in the models.
bool usesModels(List<OperationIR> operations) {
  bool declared(DartType? type) => switch (type) {
    RefType() => true,
    ListType(:final item) => declared(item),
    StreamType(:final item) => declared(item),
    MapType(:final value) => declared(value),
    _ => false,
  };
  bool media(List<MediaIR> media) => media.any((m) => declared(m.type));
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
/// admits no value (`Never`).
bool unmakeable(List<OperationIR> operations) {
  bool none(DartType type) {
    final t = aliased(type);
    return t is NeverType && !t.nullable;
  }

  return [
    for (final op in operations) ...[
      for (final p in op.params)
        if (p.required) p.type,
      if (op.body case final body? when body.required) body.type,
    ],
  ].any(none);
}

/// [type], or the type the typedefs it names stand for, nullable where one
/// of them is.
DartType aliased(DartType type) {
  var t = type;
  var nullable = t.nullable;
  while (t is RefType && t.decl is AliasDecl) {
    t = (t.decl as AliasDecl).target;
    nullable = nullable || t.nullable;
  }
  return nullable ? t.asNullable : t;
}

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
