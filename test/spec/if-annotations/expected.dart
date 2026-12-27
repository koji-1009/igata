/// No keyword of then says a type: base64 is text, format says no bytes in 3.1, and no string is a double.
class Note {
  required String kind;
  String? image;
  String? file;
  String? size;
}

/// Of a number it says one, for values no Dart type tells apart: ignored with a warning.
typedef Price = num;
