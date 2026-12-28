typedef Cond = Never;

sealed class StringOrNum { // oneOf
  StringOrNumString(String),
  StringOrNumNum(num),
}

typedef Contains = List<StringOrNum>;
