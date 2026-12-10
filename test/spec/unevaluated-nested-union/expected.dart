class Cat implements CatOrDog {
  required String meow;
}

class Dog implements CatOrDog {
  required String bark;
}

class Bird implements Animal {
  required String chirp;
}

sealed class CatOrDog implements Animal { // oneOf
  Cat,
  Dog,
}

sealed class Animal { // anyOf
  CatOrDog,
  Bird,
}
