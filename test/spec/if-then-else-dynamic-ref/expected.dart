class Kind {
  required KindKind kind;
}

enum KindKind {
  a('a'),
  b('b'),
}

/// kind is declared through $dynamicRef: then asks x where it is a and else y where it is b, a class each.
sealed class Declared { // oneOf
  DeclaredObject1,
  DeclaredObject2,
}

class DeclaredObject1 implements Declared {
  String get kind => 'a';
  required Object? x;
}

class DeclaredObject2 implements Declared {
  String get kind => 'b';
  required Object? y;
}

enum KindValue {
  a('a'),
  b('b'),
}

/// kind's values are listed through $dynamicRef.
sealed class Listed { // oneOf
  ListedObject1,
  ListedObject2,
}

class ListedObject1 implements Listed {
  String get kind => 'a';
  required Object? x;
}

class ListedObject2 implements Listed {
  String get kind => 'b';
  required Object? y;
}

class KindInner {
  required KindInnerKind kind;
}

enum KindInnerKind {
  a('a'),
  b('b'),
}

typedef KindHolder = KindInner;

/// Declared through the target's $ref, which resolves against its own $id.
sealed class DeclaredById { // oneOf
  DeclaredByIdObject1,
  DeclaredByIdObject2,
}

class DeclaredByIdObject1 implements DeclaredById {
  String get kind => 'a';
  required Object? x;
}

class DeclaredByIdObject2 implements DeclaredById {
  String get kind => 'b';
  required Object? y;
}

enum KindValueInner {
  a('a'),
  b('b'),
}

typedef KindValueHolder = KindValueInner;

/// Listed through the property's target's $ref, which resolves against its own $id.
sealed class ListedById { // oneOf
  ListedByIdObject1,
  ListedByIdObject2,
}

class ListedByIdObject1 implements ListedById {
  String get kind => 'a';
  required Object? x;
}

class ListedByIdObject2 implements ListedById {
  String get kind => 'b';
  required Object? y;
}

enum Letter {
  a('a'),
  b('b'),
  c('c'),
}

enum NoAItem {
  b('b'),
  c('c'),
}

/// The items are listed through $dynamicRef: those contains rejects.
typedef NoA = List<NoAItem>;
