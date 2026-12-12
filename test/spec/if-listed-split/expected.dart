/// if admits some listed values and not the others: then: false leaves those it does not; patternProperties checks the keys a pattern matches.
enum Patterns {
  value1(<String, Object?>{'a1': 1}),
}

/// additionalProperties checks the keys no property or pattern has.
enum Additional {
  value1(<String, Object?>{'a': 1, 'x': 1}),
}

/// propertyNames checks each key.
enum Names {
  value1(<String, Object?>{'b': 1}),
}

/// dependentSchemas checks the objects with its key.
enum Dependent {
  value1(<String, Object?>{'a': 1}),
}

/// dependentRequired asks the objects with its key for the others.
enum DependentKeys {
  value1(<String, Object?>{'a': 1}),
}

/// prefixItems checks the first items, and items those past them.
enum Prefix {
  value1(<Object?>['x', 1]),
}

/// items alone checks every item.
enum Items {
  value1(<Object?>[1]),
}

/// maxItems counts the items; uniqueItems: false asks nothing.
enum Counted {
  value1(<Object?>[1, 2]),
}

/// uniqueItems checks for an item twice.
enum Unique {
  value1(<Object?>[1, 1]),
}

/// contains counts the items it matches, minContains asking for two.
enum Contains {
  value1(<Object?>['a']),
  value2(<Object?>['b']),
}

/// maxContains counts them too.
enum ContainsAtMost {
  value1(<Object?>['a', 'a']),
}

/// The values if admits are met with then, the others with else: a oneOf of the two.
enum Sides {
  value1(<String, Object?>{'kind': 'a'}),
  value2(<String, Object?>{'kind': 'b'}),
}

/// A pattern Dart cannot read decides nothing.
enum Unread {
  value1(<String, Object?>{'a1': 1}),
  value2(<String, Object?>{'b': 1}),
}

/// Nor in contains, though if asks only of arrays, which no listed value is but the first.
enum ContainsUnread {
  value1(<Object?>['a']),
  b('b'),
}

/// Nor in an anyOf member, or in an if in if.
enum AnyOfUnread {
  a('a'),
  b('b'),
}

/// not lists values its own not leaves out of its enum.
enum NestedNot {
  a('a'),
}

/// A pattern Dart cannot read in that not decides nothing.
enum NestedNotUnread {
  a('a'),
  b('b'),
}
