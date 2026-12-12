class Base {
  String? a;
  String? b;
}

/// A closed object admits no key its $dynamicRef target names that it does not declare.
class Closed {
  String? a;
  closed;
}

class BaseInner {
  String? a;
  String? b;
}

typedef BaseHolder = BaseInner;

/// Nor one its target names through a $ref that resolves against the target's own $id.
class ClosedById {
  String? a;
  closed;
}

class NeedsC {
  required Object? c;
}

/// Its $dynamicRef target requires a key it does not admit: no value.
typedef Unsatisfiable = Never;

class OnlyA implements Choice {
  String? a;
  closed;
}

class AlsoB implements Choice {
  required String b;
}

/// A member that is only a $dynamicRef to a closed object admits no key another member names.
sealed class Choice { // oneOf
  OnlyA,
  AlsoB,
}
