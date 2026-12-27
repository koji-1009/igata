/// The keys unevaluatedProperties asks nothing of are those the schema evaluates.
class Base {
  int? a;
}

/// Those of a $ref: z is left to it.
enum BesideRef {
  value1(<String, Object?>{'a': 1}),
}

/// Those of each member that admits the value, true of none: c is left to it, and an a that is no integer.
enum ByMembers {
  value1(<String, Object?>{'a': 1}),
  value2(<String, Object?>{'b': 1}),
  x('x'),
}

/// Those of an if that admits it: b is left to it.
enum ByIf {
  value1(<String, Object?>{'a': 1}),
}

/// And of then or else: the b of an object without a is left to it.
enum BySides {
  value1(<String, Object?>{'a': 1, 'b': 1}),
  value2(<String, Object?>{'c': 1}),
}

/// Those of a dependentSchemas whose key it has: the b of an object without a is left to it.
enum ByDependent {
  value1(<String, Object?>{'a': 1}),
  value2(<String, Object?>{'a': 1, 'b': 1}),
}

/// Those a pattern matches: b is left to it.
enum ByPattern {
  value1(<String, Object?>{'ab': 1}),
}

/// And every key, of an additionalProperties or an unevaluatedProperties in a member, which rejects the other values.
enum ByOthers {
  value1(<String, Object?>{'a': 1}),
  value2(<String, Object?>{'a': 1, 'b': 2}),
}

/// A pattern Dart cannot read decides none.
enum Undecided {
  value1(<String, Object?>{'ab': 1}),
}

/// Nor one in a reference's target.
enum UndecidedReferred {
  value1(<String, Object?>{'ab': 1}),
}

typedef Patterned = Map<String, Object?>;

/// Nor one in a member, which may admit the value or not.
enum UndecidedMember {
  value1(<String, Object?>{'a': 'x'}),
}

/// Nor one in an if, which is warned of.
enum UndecidedIf {
  value1(<String, Object?>{'a': 'x'}),
}

/// So with items: those past prefixItems are left to unevaluatedItems.
enum FirstItems {
  value1(<Object?>[1]),
  x('x'),
}

/// None past items, or an unevaluatedItems in a member, which rejects the other values.
enum EveryItem {
  value1(<Object?>[2, 2]),
  value2(<Object?>[1]),
}

/// Those contains does not match.
enum OtherItems {
  value1(<Object?>['a', 1]),
}

/// A pattern Dart cannot read decides none.
enum UndecidedItems {
  value1(<Object?>['a']),
}
