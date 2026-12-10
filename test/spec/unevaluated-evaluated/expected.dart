/// A key a member's pattern matches is evaluated.
class Patterned {
  required String xId; // 'x-id'
  Map<String, String> additionalProperties;
}

/// The keys dependentRequired names are keys of the object, which nothing evaluates here.
class DependentKeys {
  String? a;
  String? d;
  closed;
}

/// A member's own unevaluatedItems evaluates every item, for the unevaluatedItems around it.
typedef MemberItems = List<String>;

/// contains evaluates no item where maxContains is 0.
typedef NoneContained = List<num>;
