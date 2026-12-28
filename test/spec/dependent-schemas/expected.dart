/// A key present asks what its schema asks, here another key: a class without the key, and one as the schema says.
sealed class Required { // anyOf
  RequiredObject1,
  RequiredObject2,
}

class RequiredObject1 implements Required {
  String? b;
  absent 'a';
}

class RequiredObject2 implements Required {
  String? a;
  required String b;
}

/// So when its schema types keys too; other kinds the type names pass.
sealed class Typed { // anyOf, or null
  TypedObject1,
  TypedObject2,
}

class TypedObject1 implements Typed {
  Map<String, Object?> additionalProperties;
  absent 'card';
}

class TypedObject2 implements Typed {
  String? card;
  required String billing;
}

/// A schema no object with the key matches leaves the key out.
class Closed {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

/// A schema every object matches asks nothing.
class Open {
  String? a;
}

/// A schema of a key is located under dependentSchemas.
sealed class Located { // anyOf
  LocatedObject1,
  LocatedObject2,
}

class LocatedObject1 implements Located {
  Map<String, Object?> additionalProperties;
  absent 'a';
}

class LocatedObject2 implements Located {
  String? b;
}

/// Both ask id and created where number is there, which 3.1 then has both ways; without number, a view leaves them out: id is not sent, created is not returned.
sealed class Card { // anyOf
  CardObject1,
  CardObject2,
}

class CardObject1 implements Card {
  String? id;
  absent 'number';
}

class CardObject2 implements Card {
  String? number;
  required String id;
  required String created;
}

/// Both ask id and created where number is there, which 3.1 then has both ways; without number, a view leaves them out: id is not sent, created is not returned.
sealed class CardInput { // anyOf
  CardInputObject1,
  CardInputObject2,
}

class CardInputObject1 implements CardInput {
  String? created;
  absent 'number';
}

class CardInputObject2 implements CardInput {
  String? number;
  required String id;
  required String created;
}

// POST /cards
mutation postCards: PostCardsOperation -> PostCardsResult {
  CardInput? body; // application/json
  /// ok
  200 PostCardsResult200: Card (application/json);
  unexpected PostCardsResultUnexpected;
  other PostCardsResultOther;
  future PostCardsResultFuture;
  dataOrThrow: Card;
  dataOrNull: Card?;
}
