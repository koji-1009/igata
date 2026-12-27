/// `oneOf`: the values two members admit left out of the members that list
/// them, read from what the members admit and what their keywords decide.
library;

import '../../loader/document.dart';
import '../refutation.dart';
import '../semantics_ir.dart';
import 'infos.dart';

/// Of a schema met with what its Dart type does not say, or a union
/// [withoutShared] left `null` out of, the schema as it reads itself:
/// `Lowering` gives both one declaration.
final Expando<Info> declaredAs = Expando();

/// The values [info] lists, in each member of its union where it is one.
List<Object?> _listedBy(Info info) => switch (info.union) {
  final union? => [for (final v in union.variants) ..._listedBy(v.info)],
  _ => info.literals ?? const [],
};

/// [met], the variants of [unions] met with each other and with what is
/// beside them, without the values they list that two members of a `oneOf`
/// among [unions] admit ([withoutShared], of a `oneOf` alone): a member lists
/// some only once it is met.
List<Variant> withoutSharedMet(
  Acceptance acceptance,
  List<Variant> met,
  List<UnionFacet> unions,
) {
  // The members of each `oneOf`, each with the kinds it is a member for.
  final members = <String, Map<String, (Node, int)>>{};
  for (final u in unions) {
    for (final v in u.variants) {
      for (final (member, _) in v.members) {
        final list = memberPlace(member)?.list;
        if (list == null || !list.endsWith('/oneOf')) continue;
        (members[list] ??= {}).update(
          member.key,
          (m) => (m.$1, m.$2 | v.info.effectiveKinds),
          ifAbsent: () => (member, v.info.effectiveKinds),
        );
      }
    }
  }
  bool shared(Object? value) => members.values.any(
    (of) =>
        of.values
            .where(
              (m) =>
                  m.$2 & Kind.of(value) != 0 &&
                  acceptance.acceptsAt(m.$1, value) == true,
            )
            .length >
        1,
  );
  return [
    for (final v in met)
      if (!_listedBy(v.info).any(shared))
        v
      else if (leaving(shared(null) ? withoutNull(v.info) : v.info, shared)
          case final left when !left.isNever)
        v.admitting(left),
  ];
}

/// [members], those of a `oneOf`, without the values two of them
/// admit. oneOf admits a value only one member admits, so a value a member
/// lists (`enum`, `const`) and another lists or admits is in neither: it is
/// left out of the members that list it. One that admits it by its kind
/// (`string` for `"a"`) keeps it, as a Dart type cannot leave it out;
/// `boolean` lists `true` and `false` where another member lists one of
/// them, and a member whose one object is `{}` (closed to every key, or
/// `maxProperties: 0`) lists it, a member of no object where that is left
/// out. `null` is left out of every member where two admit it. A member
/// counts a value only where its keywords decide it admits it
/// ([Acceptance.acceptsAt]).
List<Variant> withoutShared(Acceptance acceptance, List<Variant> members) {
  bool admitsNull(Variant v) =>
      v.info.admitsNull && acceptance.acceptsAt(v.member, null) == true;
  Info nullOut(Info info) {
    final out = withoutNull(info);
    if (info.union != null) declaredAs[out] = declaredAs[info] ?? info;
    return out;
  }

  final variants = members.where(admitsNull).length < 2
      ? members
      : [
          for (final v in members)
            v.info.admitsNull ? v.admitting(nullOut(v.info)) : v,
        ];

  final lists = [
    for (final v in variants) [for (final x in _listedBy(v.info)) ?x],
  ];
  final expanded = List.filled(variants.length, false);
  if (lists.any((l) => l.any((v) => v is bool))) {
    for (var i = 0; i < variants.length; i++) {
      final info = variants[i].info;
      if (info.literals == null &&
          info.union == null &&
          info.effectiveKinds & ~Kind.nul == Kind.boolean) {
        lists[i] = const [true, false];
        expanded[i] = true;
      }
    }
  }
  // The members whose one object is the empty one.
  final empty = [
    for (final v in variants)
      v.info.literals == null &&
          v.info.union == null &&
          v.info.effectiveKinds & ~Kind.nul == Kind.object &&
          emptyObjectOnly(v.info.object),
  ];
  if (empty.contains(true)) {
    for (var i = 0; i < variants.length; i++) {
      if (empty[i]) lists[i] = const [<String, Object?>{}];
    }
  }
  // A member counts a value only where its keywords say it admits it: its
  // type admits more where one of them is ignored (an `if`). One that
  // lists none counts those it admits by its keywords (`type: string`
  // for `"a"`), of the kinds it is a member for: the `null` that
  // [addNull] adds is of the schema whose keywords admit the others too.
  final twice = <Object?>[];
  for (final list in lists) {
    for (final value in list) {
      if (twice.any((w) => jsonEquals(w, value))) continue;
      var count = 0;
      for (var i = 0; i < lists.length; i++) {
        if (variants[i].info.effectiveKinds & Kind.of(value) != 0 &&
            (lists[i].isEmpty || lists[i].any((w) => jsonEquals(w, value))) &&
            acceptance.acceptsAt(variants[i].member, value) == true) {
          count++;
        }
      }
      if (count > 1) twice.add(value);
    }
  }
  if (twice.isEmpty) return variants;
  bool dropped(Object? value) => twice.any((w) => jsonEquals(w, value));
  return [
    for (var i = 0; i < variants.length; i++)
      if (!lists[i].any(dropped))
        variants[i]
      else if (empty[i])
        // Of no object, null is all it may admit.
        if (variants[i].info.admitsNull)
          variants[i].admitting(
            Info(
              node: variants[i].member,
              kinds: Kind.nul,
              said: true,
              literals: const [null],
              constraint: true,
            ),
          )
        else
          variants[i].admitting(
            Info(
              node: variants[i].member,
              kinds: 0,
              said: true,
              constraint: true,
            ),
          )
      else
        variants[i].admitting(
          expanded[i]
              ? variants[i].info.copyWith(
                  literals: [
                    for (final v in const [true, false])
                      if (!dropped(v)) v,
                    if (variants[i].info.admitsNull) null,
                  ],
                  clearAlias: true,
                )
              : leaving(variants[i].info, dropped),
        ),
  ];
}
