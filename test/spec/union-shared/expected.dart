class Holder implements StringListOrHolder, StringListOrHolder2, LabelsEmpty {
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
  /// Max items: `0`
  List<Never>? none;
  LabelsEmpty? empty;
}

sealed class StringListOrHolder { // oneOf
  StringListOrHolderStringList(List<String>),
  Holder,
}

sealed class StringListOrHolder2 { // oneOf
  StringListOrHolder2StringList(List<String?>),
  Holder,
}

sealed class LabelsEmpty { // oneOf
  LabelsEmptyVariant1(List<Never>),
  Holder,
}
