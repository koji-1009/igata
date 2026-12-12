class Lizard {
  String? petType;
}

/// A discriminator tells readers of a payload where to look; it does not change what the schema accepts: Lizard admits every Cat and every Dog, which so match two members and are in neither, and the type is Lizard's.
typedef Pet = Lizard;

class Cat implements Content {
  required String petType;
  bool? meow;
}

class Dog {
  String get petType => 'dog';
  bool? bark;
}

/// Members need not be objects (GitHub's content-directory is an array).
sealed class Content { // anyOf, discriminator 'type'
  Cat = 'Cat',
  ContentCatList(List<Cat>),
}

/// The first member admits every Cat: the type is the first's.
class Animal {
  required String petType;
}

/// Members that fix the property apart are each a variant; a $ref with keywords beside it is the target's name in the discriminator.
sealed class Fixed { // oneOf, discriminator 'petType'
  FixedObject1 = 'Lizard',
  FixedObject2 = 'Cat',
}

class FixedObject1 implements Fixed {
  String get petType => 'Lizard';
}

class FixedObject2 implements Fixed {
  String get petType => 'Cat';
  bool? meow;
}
