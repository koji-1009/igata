typedef Anything = Object?;

sealed class ByC { // oneOf, or null
  ByCObject1,
  ByCList(List<Object?>),
  ByCString(String),
  ByCNum(num),
  ByCBool(bool),
}

class ByCObject1 implements ByC {
  required Object? c;
}

/// Each member asks only for keys, through $dynamicRef too: each lacks the others', and the values of other kinds, which all three admit, are left out.
sealed class Forms { // oneOf
  FormsObject1,
  FormsObject2,
  FormsObject3,
}

class FormsObject1 implements Forms {
  required Object? a;
  absent 'c';
  absent 'd';
}

/// by c
class FormsObject2 implements Forms {
  required Object? c;
  absent 'a';
  absent 'd';
}

class FormsObject3 implements Forms {
  required Anything d;
  absent 'a';
  absent 'c';
}
