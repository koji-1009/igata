/// items that admit no value admit no item, as items: false: minItems 1 leaves no array.
typedef ItemsNotMin = Never;

/// Without minItems, the empty list is left.
typedef ItemsNotAny = List<Never>;

/// Past the prefix, they end the list: of one length, a class of the items.
///
/// Min items: `1`
class PrefixThenNone(String item1);

/// Of the lengths up to the prefix's, a list.
typedef PrefixThenNoneShorter = List<String>;

/// And no array past the prefix.
typedef PrefixThenNonePast = Never;

typedef Nothing = Never;

/// So do items whose $ref target admits no value.
typedef ItemsReachNone = Never;

/// And items whose keywords meet nowhere.
typedef ItemsMeetNone = Never;

/// So do the items of two parts that meet nowhere.
typedef MetItemsNone = Never;

/// And a position of two parts that meets nowhere ends the list before it.
typedef MetPositionNone = Never;

/// A oneOf member that admits no array is left out.
typedef MemberWithoutArray = String;

/// So is one whose minItems is past a position that admits no value.
typedef MemberPrefixNone = int;
