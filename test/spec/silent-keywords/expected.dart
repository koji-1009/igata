/// A keyword igata does not know says nothing in not.
typedef NotNamed = int;

/// Nor of the values listed.
enum Listed {
  $1(1),
}

/// Nor in if.
sealed class IfNamed { // oneOf
  IfNamedString,
  IfNamedInt(int),
}

enum IfNamedString implements IfNamed {
  a('a'),
}

/// Nor in contains.
///
/// Min items: `2`
class Strings(String item1, int item2);

/// Nor in a oneOf member: a is of both.
sealed class OneOfListed { // oneOf
  OneOfListedInt,
  OneOfListedString(String),
}

enum OneOfListedInt implements OneOfListed {
  $1(1),
}

/// A oneOf member that asks a key alone leaves out the key of the other: a keyword that identifies it asks nothing.
sealed class WithA { // oneOf
  WithAObject1,
  WithAObject2,
}

class WithAObject1 implements WithA {
  required String a;
  absent 'b';
}

class WithAObject2 implements WithA {
  required String b;
  absent 'a';
}

/// Nor does one that says how it is used, or what its content is.
sealed class Content { // oneOf
  ContentObject1,
  ContentObject2,
}

class ContentObject1 implements Content {
  required String a;
  absent 'b';
}

class ContentObject2 implements Content {
  required String b;
  absent 'a';
}

/// Nor does a format, of a property either.
sealed class Format { // oneOf
  FormatObject1,
  FormatObject2,
}

class FormatObject1 implements Format {
  required Object? a;
  absent 'b';
}

class FormatObject2 implements Format {
  required Object? b;
  absent 'a';
}
