/// A closed object admits no key its members have but it does not.
class Over {
  String? a;
  closed;
}

/// Nor does a closed object without properties.
typedef EmptyOver = Map<String, Never>;

class Closed implements ClosedOrOpen {
  String? a;
  closed;
}

/// A closed member of an anyOf is closed to its own keys.
sealed class ClosedOrOpen { // anyOf
  Closed,
  ClosedOrOpenObject2,
}

class ClosedOrOpenObject2 implements ClosedOrOpen {
  String? b;
}

class Cat {
  required String kind;
}

/// A key the $ref next to it requires is one it does not admit.
typedef BesideRef = Never;

/// Nor one a nested allOf member requires.
typedef Nested = Never;
