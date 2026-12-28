/// A 3.0 Schema Object has no unevaluatedProperties: it says nothing, even without an applicator next to it.
class Base {
  String? a;
}

/// Nor next to a member's $ref: c is required as required says.
class Extended {
  String? a;
  required Object? c;
}
