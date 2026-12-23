/// `oneOf`: the values two members admit left out of the members that list
/// them, read from what the members admit and what their keywords decide.
library;

import '../refutation.dart';
import '../semantics_ir.dart';
import 'infos.dart';

/// Of a union [withoutShared] left `null` out of, the union as its schema
/// reads it: `Lowering` gives both one declaration.
final Expando<Info> unionOfNullOut = Expando();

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
    if (info.union != null) unionOfNullOut[out] = info;
    return out;
  }

  final variants = members.where(admitsNull).length < 2
      ? members
      : [
          for (final v in members)
            Variant(
              v.member,
              v.info.admitsNull ? nullOut(v.info) : v.info,
              keys: v.keys,
            ),
        ];

  List<Object?> listedBy(Info info) {
    final union = info.union;
    if (union != null) {
      return [for (final v in union.variants) ...listedBy(v.info)];
    }
    return [for (final v in info.literals ?? const <Object?>[]) ?v];
  }

  final lists = [for (final v in variants) listedBy(v.info)];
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
  // for `"a"`).
  final twice = <Object?>[];
  for (final list in lists) {
    for (final value in list) {
      if (twice.any((w) => jsonEquals(w, value))) continue;
      var count = 0;
      for (var i = 0; i < lists.length; i++) {
        if ((lists[i].isEmpty || lists[i].any((w) => jsonEquals(w, value))) &&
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
          Variant(
            variants[i].member,
            Info(
              node: variants[i].member,
              kinds: Kind.nul,
              said: true,
              literals: const [null],
              constraint: true,
            ),
            keys: variants[i].keys,
          )
        else
          Variant(
            variants[i].member,
            Info(
              node: variants[i].member,
              kinds: 0,
              said: true,
              constraint: true,
            ),
          )
      else
        Variant(
          variants[i].member,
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
          keys: variants[i].keys,
        ),
  ];
}
