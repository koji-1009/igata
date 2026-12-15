typedef NonEmpty = String;

/// true is left out of boolean; "a", which string admits by its kind, is not, with a warning on it.
sealed class Partly { // oneOf
  PartlyString(String),
  PartlyBool,
}

enum PartlyBool implements Partly {
  false$(false),
}

/// null is left out; "a" and "b" are not, with a warning on each.
typedef PartlyNull = String;

/// A schema that admits null among other values.
sealed class MaybeNull { // oneOf, or null
  MaybeNullMap(Map<String, Object?>),
  MaybeNullList(List<Object?>),
  MaybeNullNum(num),
  MaybeNullBool(bool),
}

/// null is left out of the member that lists it, and of the reference too: not const null leaves every other kind.
typedef PartlyRef = MaybeNull;

/// A warning in a schema of two types is reported once.
class TwoViews {
  int? id;
  IgataOmittable<Object?> x;
}

/// A warning in a schema of two types is reported once.
class TwoViewsInput {
  IgataOmittable<Object?> x;
}

/// unevaluatedProperties with nothing beside it to evaluate is additionalProperties; the warning is where it is.
typedef Labels = Map<String, String>;
