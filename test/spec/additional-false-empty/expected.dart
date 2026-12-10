typedef Nothing = Map<String, Never>;

/// Fields only an empty object or an empty array is a value of.
class Holder {
  required Nothing nothing;
  /// Max items: `0`
  required List<Never> none;
  Nothing? maybeNothing;
  /// Max items: `0`
  List<Never>? maybeNone;
}

/// A variant only an empty array is a value of.
sealed class EmptyOrName { // oneOf
  EmptyOrNameVariant1(List<Never>),
  EmptyOrNameString(String),
}
