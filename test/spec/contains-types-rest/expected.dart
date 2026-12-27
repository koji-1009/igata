typedef Str = String;

/// unevaluatedItems false leaves past prefixItems the items that match contains: they are of its type.
typedef Referred = List<String>;

sealed class StringOrInt { // oneOf
  StringOrIntString(String),
  StringOrIntInt(int),
}

/// So is a union, which holds the first item too.
typedef Either = List<StringOrInt>;

/// Minimum: `1`
sealed class KindsItem { // oneOf
  KindsItemObject1,
  KindsItemList(List<Object?>),
  KindsItemString(String),
  KindsItemNum(num),
}

class KindsItemObject1 implements KindsItem {
  IgataOmittable<Object?> a;
}

/// And the kinds it names, with what its keywords say of each.
typedef Kinds = List<KindsItem>;

/// Where prefixItems says every item there can be, contains, which the first always matches, asks no more than an item, a length no type says.
///
/// Max items: `2`
typedef FirstPlace = List<Object?>;

/// A then without if says nothing of an item: each matches contains, by its kind.
typedef ThenAlone = List<String>;

/// A string may be x or not: which items match no type says.
typedef Constant = List<String>;

/// Seven item schemas that say more than a kind are too many to read: contains is ignored, with a warning.
typedef SevenLengths = List<String>;
