/// Which items match contains a list does not say: it is ignored, with a warning.
typedef Tagged = List<String>;

/// So it is with its counts, in one warning.
typedef Counted = List<String>;

/// Also where none may match.
typedef NoneOf = List<String>;

/// minContains 0 alone asks nothing: there is no warning.
typedef AnyNumber = List<String>;

/// The items are not those contains describes.
typedef Untyped = List<Object?>;

/// The arrays an enum lists stay.
enum Listed {
  value1(<Object?>['a']),
  value2(<Object?>['b']),
}

/// It asks nothing of a string: there is no warning.
typedef Text = String;

/// The items contains matches are not left to unevaluatedItems, which is ignored too.
typedef Rest = List<Object?>;

/// So where a member has the contains, and it asks nothing.
typedef RestOfMember = List<Object?>;
