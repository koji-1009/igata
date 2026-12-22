class Person {
  String? name;
  String? email;
}

typedef Owner = Person;

typedef OwnerOrMap = Map<String, Object?>;

typedef OwnerOrAlike = Owner;

typedef OwnerOrClosed = Owner;

/// Min items: `2`
class Pair(String item1, int item2);

typedef PairAlias = Pair;

typedef PairOrAlike = PairAlias;
