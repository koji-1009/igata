/// With nothing beside it that evaluates more, unevaluatedProperties is additionalProperties.
class Closed {
  String? a;
  closed;
}

/// So a key it requires and does not declare admits no object.
typedef RequiresOther = Never;

/// It closes an object without properties.
typedef Empty = Map<String, Never>;

/// And types the other keys.
typedef Typed = Map<String, String>;

/// unevaluatedItems is items.
typedef Items = List<String>;
