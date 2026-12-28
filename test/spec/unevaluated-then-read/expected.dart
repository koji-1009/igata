/// Where then evaluates a property, the keys left depend on if: the if / then and unevaluatedProperties are ignored, with a warning each.
class ThenRequired {
  String? kind;
  IgataOmittable<Object?> x;
  IgataOmittable<Object?> y;
}

/// So for an if in a member the unevaluatedProperties around it reads.
class InMember {
  String? kind;
  IgataOmittable<Object?> x;
}

/// So for an if in a dependent schema: the if / then and unevaluatedProperties are ignored, with a warning each.
class InDependent {
  String? card;
  String? country;
  IgataOmittable<Object?> zip;
}

/// A then that evaluates nothing is not read: it is ignored.
class ThenEvaluatesNothing {
  String? kind;
  String? x;
  closed;
}

/// Nor is one where if evaluates only what the schema's patterns evaluate anyway.
typedef IfInPatterns = Map<String, String>;

/// Without unevaluatedProperties, then is not read.
class NotRead {
  String? kind;
  IgataOmittable<Object?> x;
}

/// A then that evaluates by its patterns is ignored too, with a warning, and so is unevaluatedProperties.
class ThenPatterns {
  String? kind;
}

/// So is one whose members evaluate.
class ThenMembers {
  String? kind;
  IgataOmittable<Object?> x;
}

/// A then that evaluates items, by prefixItems, is read: every item is a string, with no warning.
typedef ThenPrefix = List<String>;

sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

/// One that evaluates items by contains is read too: every item is a string or a number, but which items match each contains a list does not say: both are ignored, with a warning each.
typedef ThenContains = List<StringOrNum>;
