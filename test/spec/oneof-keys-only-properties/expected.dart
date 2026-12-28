/// A member with a property that admits only some values asks more than keys, so the members keep their overlap.
sealed class TypedProperty { // oneOf
  TypedPropertyObject1,
  TypedPropertyObject2,
}

class TypedPropertyObject1 implements TypedProperty {
  required String a;
  /// Min length: `1`
  String? b;
}

class TypedPropertyObject2 implements TypedProperty {
  String? a;
  required String b;
}

/// Empty properties ask nothing: each member lacks the key the other requires.
sealed class EmptyProperties { // oneOf
  EmptyPropertiesObject1,
  EmptyPropertiesObject2,
}

class EmptyPropertiesObject1 implements EmptyProperties {
  required String a;
  absent 'b';
}

class EmptyPropertiesObject2 implements EmptyProperties {
  required String b;
  absent 'a';
}
