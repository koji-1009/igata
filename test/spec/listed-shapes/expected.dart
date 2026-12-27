/// Of the objects a schema lists, those its object keywords reject are left out: one without a key it requires.
enum Required {
  value1(<String, Object?>{'a': 1}),
}

/// One of fewer keys than minProperties.
enum MinCount {
  value1(<String, Object?>{'a': 1}),
}

/// One of more keys than maxProperties.
enum MaxCount {
  value1(<String, Object?>{'a': 1}),
}

/// One with a value its property rejects.
enum PropertyValue {
  value1(<String, Object?>{'a': 2}),
}

/// One with a key the object is closed to.
enum Closed {
  value1(<String, Object?>{'a': 1}),
}

/// One with a value additionalProperties rejects.
enum Additional {
  value1(<String, Object?>{'a': 'x'}),
}

/// One with a key no pattern matches where the others are closed, or a value the pattern that matches its key rejects.
enum Patterned {
  value1(<String, Object?>{'bc': 'x'}),
}

/// One with a key propertyNames rejects.
enum Named {
  value1(<String, Object?>{'a': 1}),
}

/// Those an allOf member lists, by the keywords around it.
enum InMember {
  value1(<String, Object?>{'kind': 'y', 'extra': 1}),
}

/// Of the arrays, one with an item items rejects.
enum ArrayItems {
  value1(<Object?>['a']),
}

/// One with an item twice, where uniqueItems is true.
enum Unique {
  value1(<Object?>['a']),
}

/// None left is Never.
typedef ConstClosed = Never;
