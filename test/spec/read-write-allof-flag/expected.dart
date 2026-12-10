typedef Name = String;

/// readOnly in one allOf member of a property, next to a $ref, leaves the property out when sending.
class User {
  required Name id;
  required String name;
}

/// readOnly in one allOf member of a property, next to a $ref, leaves the property out when sending.
class UserInput {
  required String name;
}
