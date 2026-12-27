class Holder implements StringListOrHolder, StringListOrHolder2, LabelsEmpty {
  StringOrInt? a;
  IgataOmittable<StringOrInt?> b;
}

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

class Product {
  /// Price
  ///
  /// The price.
  ///
  /// Default: `0`
  /// Minimum: `0`
  @Deprecated('deprecated by the API description')
  StringOrNum? price;
  /// Its id.
  StringOrNum? id;
}

sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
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
