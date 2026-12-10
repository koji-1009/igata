sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

typedef Values = List<StringOrNum>;

typedef Nullable = List<String?>;

typedef More = List<StringOrNum>;

sealed class StringOrDouble { // oneOf
  StringOrDoubleString(String),
  StringOrDoubleDouble(double),
}

typedef Doubles = List<StringOrDouble>;

sealed class LabelsItem { // oneOf
  LabelsItemString(String),
  LabelsItemStringMap(Map<String, String>),
}

typedef Labels = List<LabelsItem>;
