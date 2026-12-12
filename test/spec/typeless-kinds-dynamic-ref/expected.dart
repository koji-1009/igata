sealed class Keyed { // oneOf, or null
  KeyedObject1,
  KeyedList(List<Object?>),
  KeyedString(String),
  KeyedNum(num),
  KeyedBool(bool),
}

class KeyedObject1 implements Keyed {
  required Object? a;
}

/// The member asks a key of objects only, through $dynamicRef: null passes it.
class Passed { // or null
  required Object? a;
}

typedef Obj = Map<String, Object?>;

/// The member's $dynamicRef target says the value is an object: minItems asks nothing of it.
typedef Said = Obj;

typedef Strs = List<String>;

/// A member with $dynamicRef is not typeless: its target says the value is an array.
///
/// Min items: `1`
typedef Typed = Strs;
