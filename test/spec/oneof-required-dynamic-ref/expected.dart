typedef Anything = Object?;

class ByC {
  required Object? c;
}

/// Each member asks only for keys, through $dynamicRef too: each lacks the others'.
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
