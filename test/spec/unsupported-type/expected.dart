/// A type JSON Schema does not have says nothing (Swagger 2.0's file).
typedef File = Object?;

/// So not of it admits nothing.
typedef NotFile = Never;

/// In a type list too.
typedef NotStringOrFile = Never;

/// Integer without number beside it as well.
typedef NotIntegerOrFile = Never;

/// An if of it admits every value: then applies.
class IfFile {
  required String a;
  String? b;
}
