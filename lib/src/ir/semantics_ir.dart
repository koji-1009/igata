/// Stage 1: what a schema admits, as far as Dart types can say it.
///
/// An [Info] is the normalized reading of one schema: the kinds of JSON value
/// it admits, the values it lists, its object and array facets, its union of
/// variants, and whether it is only a reference to a named schema. Infos do
/// not depend on the read/write view: properties keep their `readOnly` /
/// `writeOnly` flags, which lowering applies. Its parts are read apart
/// (`semantics/`): kinds, annotations, object and array facets, JSON values.
library;

import '../loader/document.dart';
import 'semantics/array_facet.dart';
import 'semantics/doc.dart';
import 'semantics/kinds.dart';
import 'semantics/object_facet.dart';

export 'semantics/array_facet.dart';
export 'semantics/doc.dart';
export 'semantics/json_values.dart';
export 'semantics/kinds.dart';
export 'semantics/object_facet.dart';

/// `discriminator`: a hint for decoding a union.
final class const Discriminator(
  /// The property whose value names the member.
  final String propertyName,

  /// Explicit `mapping` values and the nodes they name.
  final Map<String, Node> mapping,

  /// The schema that has it.
  final Node schema, [

  /// The schema its `defaultMapping` names (OpenAPI 3.2): the member a
  /// value without the property, or with a value no mapping names, is.
  final Node? defaultMapping,
]) {
  /// Of the members [variant] is of, where unions are met, the one it names:
  /// that of the union of [schema]. `null` where it is of none.
  Node? memberOf(Variant variant) => [
    for (final (member, _) in variant.members)
      if (memberPlace(member)?.list case final list?
          when list == '${schema.key}/oneOf' || list == '${schema.key}/anyOf')
        member,
  ].firstOrNull;
}

/// A union of variants (`oneOf`, `anyOf`), each already met with the
/// keywords beside it.
final class UnionFacet(
  /// The variants, in document order.
  final List<Variant> variants, {

  /// `oneOf` (exactly one member admits the value) rather than `anyOf`.
  required final bool exactlyOne,

  /// The discriminator, if any.
  final Discriminator? discriminator,

  /// Whether the values of the kinds no variant admits pass it: the
  /// keywords of its schema and members make them some kinds only, and none
  /// says its kinds. Where a schema met with it says other kinds, their
  /// values pass it (see `Analyzer.meet`).
  final bool passes = false,
});

/// One variant of a union: its schema read with the keywords beside the
/// union.
final class Variant(
  /// The member as written: of unions met, the first one's.
  final Node member,

  /// What the variant admits.
  final Info info, {

  /// Of a `oneOf` member that asks nothing but some keys
  /// (`{required: [a]}`), or nothing but some keys of the values of a
  /// reference (`{$ref: Lookup, required: [id]}`): those keys. Other
  /// members of the `oneOf` that ask them of the same values lack them (see
  /// `Lowering`).
  final MemberKeys? keys,

  /// Of unions met, the others' members it meets [member] with, each with
  /// its keys, as [keys] are of [member].
  final List<(Node, MemberKeys?)> metWith = const [],
}) {
  /// The members it is of, of each union met, with their keys.
  List<(Node, MemberKeys?)> get members => [(member, keys), ...metWith];

  /// The same member, where it admits [info].
  Variant admitting(Info info) =>
      Variant(member, info, keys: keys, metWith: metWith);
}

/// Where [member] is written as a member of a `oneOf` or `anyOf`: that
/// list, by its key ([Node.key]), and its position there. `null` where it
/// is written elsewhere, as `then` and `else` are.
({String list, int position})? memberPlace(Node member) {
  final match = _memberPlace.firstMatch(member.key);
  return match == null
      ? null
      : (list: match[1]!, position: int.parse(match[2]!));
}

final _memberPlace = RegExp(r'^(.*/(?:oneOf|anyOf))/([0-9]+)$', dotAll: true);

/// The keys a `oneOf` member asks for, all it asks ([Variant.keys]).
final class const MemberKeys(
  /// The keys.
  final List<String> names, {

  /// Where the member asks them of the values of a `$ref` or `$dynamicRef`
  /// beside them and nothing else: the key of the schema it reaches. `null`
  /// where it asks them of every value.
  final String? beside,

  /// The schemas of its `allOf` it asks them by, beside that `$ref`: they may
  /// ask something of values of other kinds.
  final List<Node> asks = const [],
});

/// What several schemas met into one are known by ([Info.meets]).
final class const Meets(
  /// The same for every meet of them, in whatever order: the lowering knows
  /// by it one reached again inside itself.
  final String key,

  /// The same for those met in one order alone, which is that of the fields,
  /// the members and the references they have.
  final String inOrder, {

  /// The one schema this is, but for the keys that schemas not read declare
  /// inside it (`Analyzer.valueAt`).
  final Info? declaring,
});

/// The normalized reading of a schema.
final class Info({
  /// The schema it reads (the first one, for a met schema).
  required final Node node,

  /// The kinds of value `type`, `const` or `enum` say it admits ([Kind]
  /// bits; 0 admits none); when none of them is there, those a schema met
  /// with it that says its kinds passes: every kind, but those a `not`
  /// leaves out.
  final int kinds = Kind.all,

  /// Whether `type`, `const` or `enum` (in it or a schema met with it) said
  /// [kinds].
  final bool said = false,

  /// The kinds `type` says, in it and the schemas met with it (every kind
  /// where none says them): those before the values it lists narrow
  /// [kinds], which name a variant of it (`Lowering`).
  final int typed = Kind.all,

  /// The values it admits, when it lists them (`enum`, `const`).
  final List<Object?>? literals,

  /// What it says of objects.
  final ObjectFacet? object,

  /// What it says of arrays.
  final ArrayFacet? array,

  /// `format: float` / `double`.
  final bool doubleFormat = false,

  /// `format: binary` (or binary `contentMediaType` without encoding).
  final bool binary = false,

  /// Its variants, when it is a union.
  final UnionFacet? union,

  /// The named schema it refers to and has the Dart type of, if any. What it
  /// says beside the reference, which adds nothing to that type, is in
  /// [meets] and the rest of this.
  final Node? alias,

  /// The schemas it meets by reference (`$ref`, `$dynamicRef`) that the
  /// others add something to (one they add nothing to is its [alias]), in
  /// order: where that is nothing of its Dart type, it is the first of them
  /// there (`Lowering`).
  final List<Node> refs = const [],

  /// Its annotations.
  final Doc doc = Doc.none,

  /// The annotations of its objects alone, where it admits other values too:
  /// what a dependent schema whose key every object has says of them.
  final Doc objectsDoc = Doc.none,

  /// `readOnly: true` (on it or a schema it refers to).
  final bool readOnly = false,

  /// `writeOnly: true` (on it or a schema it refers to).
  final bool writeOnly = false,

  /// Whether it says anything beyond annotations (used to tell a bare
  /// reference from one with keywords beside it).
  final bool constraint = false,

  /// What it meets, where it is the schemas of one property or item met
  /// into one (`Analyzer.meetNodes`), or a reference with what is beside it
  /// ([alias]).
  final Meets? meets,

  /// Whether its keywords for values of one kind (bounds, lengths,
  /// `pattern`, `multipleOf`), its own and those of the schemas met with it,
  /// admit a value; `null` where it has none. A value of another kind
  /// passes.
  final bool Function(Object?)? admits,
}) {
  /// The kinds of value it admits: no arrays where none has a length it
  /// admits. Keywords for values of one kind say no kind: a value of
  /// another passes them (`{ required: [a] }` admits every string).
  int get effectiveKinds =>
      array?.admitsNone ?? false ? kinds & ~Kind.array : kinds;

  /// Its annotations, with the constraints of the kinds of value it admits
  /// alone: none where it lists its values ([listsValues]), which meet them.
  /// With no others than objects, [objectsDoc] is of it.
  Doc get noted {
    final doc = effectiveKinds & ~Kind.nul == Kind.object
        ? this.doc.orElse(objectsDoc)
        : this.doc;
    final constraints = doc.constraints;
    if (constraints.isEmpty) return doc;
    final kinds = listsValues ? 0 : effectiveKinds;
    final kept = {
      for (final MapEntry(:key, :value) in constraints.entries)
        if (Doc.kindOf(key) & kinds != 0) key: value,
    };
    return kept.length == constraints.length ? doc : doc.withConstraints(kept);
  }

  /// Whether it lists its values: by `enum` or `const`, or in every member
  /// of its union that admits a value but `null`.
  bool get listsValues =>
      literals != null ||
      (union?.variants.every(
            (v) => v.info.effectiveKinds & ~Kind.nul == 0 || v.info.listsValues,
          ) ??
          false);

  /// Whether it admits no value.
  bool get isNever =>
      effectiveKinds == 0 || (literals != null && literals!.isEmpty);

  /// Whether it admits `null`.
  bool get admitsNull =>
      effectiveKinds & Kind.nul != 0 &&
      (literals == null || literals!.any((v) => v == null));

  /// A copy with other values.
  Info copyWith({
    Node? node,
    int? kinds,
    bool? said,
    int? typed,
    List<Object?>? literals,
    bool clearLiterals = false,
    ObjectFacet? object,
    bool clearObject = false,
    ArrayFacet? array,
    bool clearArray = false,
    bool? doubleFormat,
    bool? binary,
    UnionFacet? union,
    bool clearUnion = false,
    Node? alias,
    bool clearAlias = false,
    List<Node>? refs,
    Doc? doc,
    Doc? objectsDoc,
    bool? readOnly,
    bool? writeOnly,
    bool? constraint,
    Meets? meets,
    bool Function(Object?)? admits,
  }) => Info(
    node: node ?? this.node,
    kinds: kinds ?? this.kinds,
    said: said ?? this.said,
    typed: typed ?? this.typed,
    literals: clearLiterals ? null : (literals ?? this.literals),
    object: clearObject ? null : (object ?? this.object),
    array: clearArray ? null : (array ?? this.array),
    doubleFormat: doubleFormat ?? this.doubleFormat,
    binary: binary ?? this.binary,
    union: clearUnion ? null : (union ?? this.union),
    alias: clearAlias ? null : (alias ?? this.alias),
    refs: refs ?? this.refs,
    doc: doc ?? this.doc,
    objectsDoc: objectsDoc ?? this.objectsDoc,
    readOnly: readOnly ?? this.readOnly,
    writeOnly: writeOnly ?? this.writeOnly,
    constraint: constraint ?? this.constraint,
    admits: admits ?? this.admits,
    // Another value of kinds, values or facets is another schema.
    meets:
        meets ??
        (kinds == null &&
                said == null &&
                literals == null &&
                !clearLiterals &&
                object == null &&
                !clearObject &&
                array == null &&
                !clearArray &&
                union == null &&
                !clearUnion
            ? this.meets
            : null),
  );
}
