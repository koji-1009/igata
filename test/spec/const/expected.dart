enum Kind {
  user('user'),
}

enum Version {
  $1_5(1.5),
}

enum Off {
  false$(false),
}

typedef Empty = Null;

enum Pick {
  a('a'),
}

enum Shape {
  value1(<String, Object?>{'a': <Object?>[1, 'x', null], 'b': <String, Object?>{}}),
}

class Fixed {
  int get type => 1;
  num get ratio => 1.5;
  Object get pair => const <Object?>[1, 2];
  Object get shape => const <String, Object?>{'a': 1};
}
