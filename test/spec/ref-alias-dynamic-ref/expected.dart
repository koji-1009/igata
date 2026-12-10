typedef Holder = Map<String, Object?>;

/// Only a $dynamicRef: another name for what it reaches, which references to it are written as.
class Inner {
  String? a;
}

/// Annotations only: no reference, so another name for nothing.
typedef AnyValue = Object?;

class Use {
  Inner? inner;
}
