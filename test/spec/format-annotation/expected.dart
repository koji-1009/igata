/// format admits every value, so a oneOf member whose property has only it asks only for keys.
sealed class KeysOnly { // oneOf
  KeysOnlyObject1,
  KeysOnlyObject2,
}

class KeysOnlyObject1 implements KeysOnly {
  required Object? a;
  absent 'b';
}

class KeysOnlyObject2 implements KeysOnly {
  required Object? b;
  absent 'a';
}
