sealed class Either { // oneOf
  EitherObject1,
  EitherObject2,
}

sealed class EitherObject1 implements Either { // oneOf
  EitherObject1Object1,
  EitherObject1Object2,
}

class EitherObject1Object1 implements EitherObject1 {
  required String a;
  required String c;
}

class EitherObject1Object2 implements EitherObject1 {
  required int b;
  required String c;
  required Object? a;
}

class EitherObject2 implements Either {
  required int b;
  absent 'a';
}
