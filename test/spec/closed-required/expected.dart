typedef RequiresUndeclared = Never;

class Campaign {
  String? name;
  required String code;
  closed;
}

class Secret {
  required Object? secret;
}

class ThroughRef {
  required String a;
  closed;
}

typedef AllOfUndeclared = Never;

sealed class Open { // oneOf
  OpenObject1,
  OpenObject2,
}

class OpenObject1 implements Open {
  required String code;
  absent 'secret';
}

class OpenObject2 implements Open {
  required Object? secret;
  absent 'code';
}

class Patterned {
  String? code;
  required String xId; // 'x-id'
  Map<String, String> additionalProperties;
}
