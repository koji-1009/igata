/// Sets of JSON values, as far as igata reads the values a schema does not
/// admit (`not`, `contains`): every value of some kinds, values listed,
/// arrays by length and objects by the keys they have and lack and the
/// values at them.
library;

import 'semantics_ir.dart';

/// Lengths of arrays: from [min] to [max] (no bound where `null`).
final class Lengths {
  /// Creates lengths.
  const Lengths(this.min, this.max);

  /// Every length.
  static const all = Lengths(0, null);

  /// The fewest items.
  final int min;

  /// The most items, or `null`.
  final int? max;

  /// Whether every length is one of them.
  bool get isAll => min == 0 && max == null;

  /// Whether an array of [n] items has one of them.
  bool admits(int n) => n >= min && (max == null || n <= max!);

  /// The lengths of both; `null` where none is.
  Lengths? meet(Lengths other) {
    final lo = min > other.min ? min : other.min;
    final a = max;
    final b = other.max;
    final hi = a == null ? b : (b == null || a < b ? a : b);
    return hi != null && hi < lo ? null : Lengths(lo, hi);
  }

  /// The lengths of either as one range; `null` where one is between them
  /// that neither has.
  Lengths? join(Lengths other) {
    final (a, b) = min <= other.min ? (this, other) : (other, this);
    final aMax = a.max;
    if (aMax != null && aMax + 1 < b.min) return null;
    final bMax = b.max;
    return Lengths(
      a.min,
      aMax == null || bMax == null ? null : (aMax > bMax ? aMax : bMax),
    );
  }
}

/// Objects by keys: those with every key of [present] and none of [absent],
/// and at each key of [values] they have, a value of its set.
final class Keys {
  /// Creates keys.
  const Keys(this.present, this.absent, [this.values = const {}]);

  /// Every object.
  static const all = Keys({}, {});

  /// The objects these say, in their plainest form: a key whose set has
  /// every value says nothing, and one whose set has none is absent;
  /// `null` where no object is one (a key both present and absent).
  static Keys? of(
    Set<String> present,
    Set<String> absent, [
    Map<String, ValueSet> values = const {},
  ]) {
    final lacking = {...absent};
    final kept = <String, ValueSet>{};
    for (final MapEntry(:key, :value) in values.entries) {
      if (lacking.contains(key) || value.isAll) continue;
      if (value.isEmpty) {
        lacking.add(key);
      } else {
        kept[key] = value;
      }
    }
    if (present.any(lacking.contains)) return null;
    return Keys(present, lacking, kept);
  }

  /// Keys every such object has.
  final Set<String> present;

  /// Keys no such object has.
  final Set<String> absent;

  /// The values such an object has at these keys, where it has them.
  final Map<String, ValueSet> values;

  /// Whether every object is one.
  bool get isAll => present.isEmpty && absent.isEmpty && values.isEmpty;

  /// Whether [object] is one.
  bool admits(Map<String, Object?> object) =>
      present.every(object.containsKey) &&
      !absent.any(object.containsKey) &&
      values.entries.every(
        (e) => !object.containsKey(e.key) || e.value.contains(object[e.key]),
      );

  /// Whether every object [other] admits is one, as far as their keys tell:
  /// a key whose values these say is one [other] says objects lack.
  bool covers(Keys other) =>
      other.present.containsAll(present) &&
      other.absent.containsAll(absent) &&
      values.keys.every(other.absent.contains);

  /// The objects both admit; `null` where none is.
  Keys? meet(Keys other) {
    final values = {...this.values};
    for (final MapEntry(:key, :value) in other.values.entries) {
      final mine = values[key];
      values[key] = mine == null ? value : mine.intersect(value);
    }
    return of(
      {...present, ...other.present},
      {...absent, ...other.absent},
      values,
    );
  }

  /// The objects either admits, where keys say them: those with a key and
  /// those without it, alike otherwise, are those whose value at the key,
  /// where they have it, is one the first admits there. `null` for any
  /// others.
  Keys? join(Keys other) {
    for (final (x, y) in [(this, other), (other, this)]) {
      for (final key in x.present) {
        if (!y.absent.contains(key)) continue;
        final rest = Keys(
          {...x.present}..remove(key),
          x.absent,
          {...x.values}..remove(key),
        );
        final others = Keys(y.present, {...y.absent}..remove(key), y.values);
        if (rest.covers(others) && others.covers(rest)) {
          return of(rest.present, rest.absent, {
            ...rest.values,
            key: ?x.values[key],
          });
        }
      }
    }
    return null;
  }
}

/// A set of JSON values: every value of [kinds], the values [values] lists,
/// the arrays [arrays] says and the objects [objects] says.
final class ValueSet {
  const ValueSet._(this.kinds, this.values, this.arrays, this.objects);

  /// The set of these values, in its plainest form: a kind whose every value
  /// is in it is in [kinds].
  factory ValueSet({
    int kinds = 0,
    List<Object?> values = const [],
    Lengths? arrays,
    Keys? objects,
  }) {
    var k = kinds;
    if (arrays != null && arrays.isAll) k |= Kind.array;
    if (objects != null && objects.isAll) k |= Kind.object;
    final listed = <Object?>[];
    for (final v in values) {
      if (!listed.any((w) => jsonEquals(v, w))) listed.add(v);
    }
    if (listed.contains(null)) k |= Kind.nul;
    if (listed.contains(true) && listed.contains(false)) k |= Kind.boolean;
    final a = k & Kind.array != 0 ? null : arrays;
    final o = k & Kind.object != 0 ? null : objects;
    bool covered(Object? v) =>
        Kind.of(v) & k != 0 ||
        (v is List<Object?> && a != null && a.admits(v.length)) ||
        (v is Map<String, Object?> && o != null && o.admits(v));
    return ValueSet._(
      k,
      [
        for (final v in listed)
          if (!covered(v)) v,
      ],
      a,
      o,
    );
  }

  /// No value.
  static const none = ValueSet._(0, [], null, null);

  /// Every value.
  static const all = ValueSet._(Kind.all, [], null, null);

  /// The kinds whose every value is in the set.
  final int kinds;

  /// Values in the set of kinds not in [kinds], beyond those [arrays] and
  /// [objects] say.
  final List<Object?> values;

  /// The arrays in it by length, where not every array is.
  final Lengths? arrays;

  /// The objects in it by keys, where not every object is.
  final Keys? objects;

  /// Whether it has no value.
  bool get isEmpty =>
      kinds == 0 && values.isEmpty && arrays == null && objects == null;

  /// Whether it has every value.
  bool get isAll => kinds == Kind.all;

  /// The kinds it has a value of.
  int get kindsOf {
    var k = kinds;
    for (final v in values) {
      k |= Kind.of(v);
    }
    if (arrays != null) k |= Kind.array;
    if (objects != null) k |= Kind.object;
    return k;
  }

  /// Whether [value] is in it.
  bool contains(Object? value) {
    if (Kind.of(value) & kinds != 0) return true;
    final a = arrays;
    if (value is List<Object?> && a != null && a.admits(value.length)) {
      return true;
    }
    final o = objects;
    if (value is Map<String, Object?> && o != null && o.admits(value)) {
      return true;
    }
    return values.any((w) => jsonEquals(value, w));
  }

  /// The values of either; `null` where no set of these says them: lengths
  /// with a gap between them, objects by keys [Keys.join] does not join.
  ValueSet? union(ValueSet other) {
    final k = kinds | other.kinds;
    Lengths? arrays;
    if (k & Kind.array == 0) {
      final a = this.arrays;
      final b = other.arrays;
      if (a != null && b != null) {
        arrays = a.join(b);
        if (arrays == null) return null;
      } else {
        arrays = a ?? b;
      }
    }
    Keys? objects;
    if (k & Kind.object == 0) {
      final a = this.objects;
      final b = other.objects;
      if (a != null && b != null) {
        objects = a.join(b);
        if (objects == null) return null;
      } else {
        objects = a ?? b;
      }
    }
    return ValueSet(
      kinds: k,
      values: [...values, ...other.values],
      arrays: arrays,
      objects: objects,
    );
  }

  /// The values in both.
  ValueSet intersect(ValueSet other) {
    final a = _lengths;
    final b = other._lengths;
    final x = _keys;
    final y = other._keys;
    return ValueSet(
      kinds: kinds & other.kinds,
      values: [
        for (final v in values)
          if (other.contains(v)) v,
        for (final v in other.values)
          if (contains(v)) v,
      ],
      arrays: a == null || b == null ? null : a.meet(b),
      objects: x == null || y == null ? null : x.meet(y),
    );
  }

  /// Its arrays by length, every length where it has every array.
  Lengths? get _lengths => kinds & Kind.array != 0 ? Lengths.all : arrays;

  /// Its objects by keys, every object where it has every object.
  Keys? get _keys => kinds & Kind.object != 0 ? Keys.all : objects;

  /// The values of the kinds [kinds] names.
  ValueSet within(int kinds) => intersect(ValueSet(kinds: kinds));
}
