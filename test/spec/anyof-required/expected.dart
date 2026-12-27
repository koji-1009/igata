/// anyOf admits an object with both keys, so no class leaves one out.
sealed class Contact { // anyOf
  ContactObject1,
  ContactObject2,
}

class ContactObject1 implements Contact {
  required String email;
  String? phone;
}

class ContactObject2 implements Contact {
  String? email;
  required String phone;
}

/// Without type, a value of another kind passes every keyword.
sealed class PatternUpdate { // anyOf, or null
  PatternUpdateObject1,
  PatternUpdateList(List<Object?>),
  PatternUpdateString(String),
  PatternUpdateNum(num),
  PatternUpdateBool(bool),
  PatternUpdateObject2,
}

class PatternUpdateObject1 implements PatternUpdate {
  required String pattern;
  String? delimiter;
  required int version;
}

class PatternUpdateObject2 implements PatternUpdate {
  String? pattern;
  required String delimiter;
  required int version;
}
