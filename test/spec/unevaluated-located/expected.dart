/// Next to an applicator, unevaluatedProperties is located where it is.
class PropertiesSchema {
  String? a;
  String? b;
  Map<String, String> additionalProperties;
}

/// So is unevaluatedItems.
typedef ItemsSchema = List<Object?>;

/// And the contains whose items it says.
typedef ContainsSchema = List<String>;

/// And the prefix items it tells match the contains or not.
typedef PrefixSchema = List<Object?>;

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

/// And a contains in if, read for the items it evaluates.
typedef IfContains = List<String>;

/// And one in then.
typedef ThenContains = List<String>;

/// And one in else.
typedef ElseContains = List<String>;
