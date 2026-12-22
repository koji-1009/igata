class Holder implements StringListOrHolder, StringListOrHolder2 {
  StringOrInt? a;
  IgataOmittable<StringOrInt?> b;
}

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

class Labels {
  List<String>? names;
  List<String?>? marks;
  StringListOrHolder? name;
  StringListOrHolder2? mark;
}

sealed class StringListOrHolder { // oneOf
  StringListOrHolderStringList(List<String>),
  Holder,
}

sealed class StringListOrHolder2 { // oneOf
  StringListOrHolder2StringList(List<String?>),
  Holder,
}
