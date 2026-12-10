/// A discriminator tells readers of a payload where to look; it does not change what the schema accepts, so the type is the oneOf as written. A member that fixes the property (Dog) has it as a constant.
sealed class Pet { // oneOf, discriminator 'petType'
  Cat = 'cat', 'kitty',
  Dog = 'dog',
  Lizard = 'Lizard',
}

class Cat implements Pet, Content, Animal {
  required String petType;
  bool? meow;
}

class Dog implements Pet {
  String get petType => 'dog';
  bool? bark;
}

class Lizard implements Pet {
  String? petType;
}

/// Members need not be objects (GitHub's content-directory is an array).
sealed class Content { // anyOf, discriminator 'type'
  Cat = 'Cat',
  ContentCatList(List<Cat>),
}

sealed class Animal { // oneOf, discriminator 'petType'
  AnimalObject1 = 'Lizard',
  Cat = 'Cat',
}

class AnimalObject1 implements Animal {
  required String petType;
}
