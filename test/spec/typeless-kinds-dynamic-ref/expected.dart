class Keyed {
  required Object? a;
}

/// The member asks a key of objects only, through $dynamicRef: null passes it.
typedef Passed = Keyed?;

typedef Obj = Map<String, Object?>;

/// The member's $dynamicRef target says the value is an object: minItems asks nothing of it.
typedef Said = Obj;

typedef Strs = List<String>;

/// A member with $dynamicRef is not typeless: its target says the value is an array.
///
/// Min items: `1`
typedef Typed = Strs;
