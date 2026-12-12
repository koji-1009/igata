/// The one string maxLength leaves passes the member's required but not its not.
class NotInAnyOf {
  required Object? a;
}

/// So in an allOf member.
class NotInAllOf {
  required Object? a;
}

/// The empty string the inner member's maxLength leaves fails its not, so it passes neither member.
class NestedNot {
  required Object? a;
}

/// null passes both members of the member's oneOf, so it fails that oneOf.
sealed class OneOfInAnyOf { // oneOf
  OneOfInAnyOfObject1,
  OneOfInAnyOfObject2,
}

class OneOfInAnyOfObject1 implements OneOfInAnyOf {
  required Object? a;
  required Object? b;
  absent 'c';
}

class OneOfInAnyOfObject2 implements OneOfInAnyOf {
  required Object? a;
  required Object? c;
  absent 'b';
}
