/// Next to an applicator, unevaluatedProperties is located where it is.
class PropertiesSchema {
  String? a;
  String? b;
  Map<String, String> additionalProperties;
}

/// So is unevaluatedItems.
typedef ItemsSchema = List<Object?>;

/// Where then and else evaluate depends on if: a class each, closed to the keys it evaluates, and what they hold is located where it is.
sealed class Conditional { // oneOf
  ConditionalObject1,
  ConditionalObject2,
}

class ConditionalObject1 implements Conditional {
  String get kind => 'a';
  String? x;
  closed;
}

class ConditionalObject2 implements Conditional {
  ConditionalObject2Kind? kind;
  String? y;
  closed;
}

enum ConditionalObject2Kind {
  b('b'),
}
