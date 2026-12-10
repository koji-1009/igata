class Cat implements MaybePet {
  required String meow;
}

class Dog implements MaybePet {
  required String bark;
}

sealed class MaybePet { // oneOf, or null
  Cat,
  Dog,
}

typedef Pet = MaybePet;
