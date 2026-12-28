class Cat {
  String? kind;
}

/// A 3.0 Schema Object has no unevaluatedProperties: it says nothing, so x is required as required says.
class Ignored {
  String? kind;
  required Object? x;
}
