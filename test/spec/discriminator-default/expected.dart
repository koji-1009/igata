/// defaultMapping names the member a value without the property, or with a value nothing maps, is tried as first.
sealed class Pet { // oneOf, discriminator 'petType'
  Cat = 'cat', 'Cat',
  Dog = 'dog', 'Dog',
  Other = 'Other', default,
}

class Cat implements Pet, Inline {
  required String petType;
  required bool meow;
}

class Dog implements Pet {
  required String petType;
  required bool bark;
}

class Other implements Pet {
  String? petType;
  required String name;
}

/// A URI reaches an inline member.
sealed class Inline { // anyOf, discriminator 'petType'
  Cat = 'Cat',
  InlineObject2 = default,
}

class InlineObject2 implements Inline {
  required String name;
}
