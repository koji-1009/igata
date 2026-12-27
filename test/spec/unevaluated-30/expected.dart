/// A 3.0 Schema Object has no unevaluatedProperties: it says nothing.
class Cat {
  String? kind;
}

/// Nor next to an allOf: x is required as required says.
class Extended {
  String? kind;
  required Object? x;
}
