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

/// Author is inside it, and typed before its fields are known: both members of Author stay.
class Writer implements Author {
  required String pen;
  Author? friend;
}

sealed class Author { // anyOf
  AuthorObject1,
  Writer,
}

class AuthorObject1 implements Author {
  IgataOmittable<Object?> meta;
}

/// So for the items of a tuple.
///
/// Min items: `2`
class Line(String item1, Link item2) implements Link;

sealed class Link { // anyOf
  LinkList1,
  Line,
}

/// Min items: `1`
class LinkList1(String item1) implements Link;

/// And for classes that are items of the members' tuples.
class Cat {
  required String id;
  Dog? friend;
}

class Dog {
  required int id;
  Seat? seat;
}

sealed class Seat { // oneOf
  SeatList1,
  SeatList2,
}

/// Min items: `1`
class SeatList1(Cat item1) implements Seat;

/// Min items: `1`
class SeatList2(Dog item1) implements Seat;
