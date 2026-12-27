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

/// Author is inside it, and typed before its fields are known: no member of Author admits the other's values, and both stay.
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

/// Holds a Reader, which it is: it admits every value of the other member, before its fields are known too.
class Book {
  String? name;
  Reader? reader;
  Shelf? shelf;
}

typedef Reader = Book;

/// Book too, by way of Reader.
typedef Shelf = Reader;

class Full {
  required String id;
  Item? parent;
  IgataOmittable<Object?> data;
}

/// So it is where the union comes first: what Full alone has is kept.
typedef Item = Full;

sealed class CrateOrString { // anyOf
  CrateOrStringCrate(Crate),
  CrateOrStringString(String),
}

class Load {
  required String id;
  CrateOrString? holder;
  IgataOmittable<Object?> data;
}

/// And where it is in a union of the fields too.
typedef Crate = Load;

class Kit {
  List<Map<String, Part>>? parts;
}

/// Of two classes that are the same field for field, one stays.
typedef Part = Kit;

/// A tuple is compared by all its items: Link has one of one item, and both stay.
///
/// Min items: `2`
class Line(String item1, Link item2) implements Link;

sealed class Link { // anyOf
  LinkList1,
  Line,
}

/// Min items: `1`
class LinkList1(String item1) implements Link;

/// So are two tuples, by all the fields of the classes in them: Cat is not Dog.
class Cat {
  required String id;
  CatKin? kin;
  Dog? friend;
}

class CatKin {
  IgataOmittable<Object?> id;
  IgataOmittable<Object?> kin;
  IgataOmittable<Object?> friend;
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

/// Hen and Cock are alike, and so are the tuples of them: they are one, as where Nest is first.
class Hen {
  Cock? mate;
  Nest? nest;
}

class Cock {
  Hen? mate;
  Nest? nest;
}

class Nest(Hen item1);

class Base {
  required String id;
  BaseNext? next;
}

class BaseNext {
  IgataOmittable<Object?> id;
  IgataOmittable<Object?> next;
}

/// Restates a union of Base, which adds nothing: it is Base.
typedef Same = Base;
