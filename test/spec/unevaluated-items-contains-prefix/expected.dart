/// Every value prefixItems lists matches contains, so the prefix item counts: one more item at most.
typedef Always = List<String>;

/// No value prefixItems lists matches contains, so a matching item follows the prefix item.
typedef Never2 = List<String>;

/// contains says only a kind, which every prefix item is: it is the one item.
class OfKind(String item1);

enum FewerItem1 {
  abc('abc'),
}

/// Both prefix items match contains, which admits one at most: the second is not admitted.
typedef Fewer = List<FewerItem1>;

/// The first two prefix items match contains, which admits one at most, and the third does not: only the first is admitted.
class MatchedFirst(MatchedFirstItem1 item1);

enum MatchedFirstItem1 {
  a('a'),
}

/// contains: true matches every item, the prefix item too: three at most.
typedef AnyItem = List<Object?>;

/// maxContains 0: no item matches contains, so it evaluates none, and the prefix item never does: the type says every item there can be.
typedef NoneMatch = List<String>;

/// So where no type says the values contains does not admit: the prefix item is none of them.
typedef NoneMatchUnsaid = List<String>;

sealed class NoneBesideItemsItem { // oneOf
  NoneBesideItemsItemObject1,
  NoneBesideItemsItemList(List<Object?>),
  NoneBesideItemsItemString(String),
  NoneBesideItemsItemNum(num),
  NoneBesideItemsItemBool(bool),
}

class NoneBesideItemsItemObject1 implements NoneBesideItemsItem {
  Map<String, Object?> additionalProperties;
  absent 'x';
}

/// Where a member evaluates every item, the items past the prefix item are those contains does not admit.
typedef NoneBesideItems = List<NoneBesideItemsItem?>;

/// So are the items another contains evaluates: objects without x follow the string, so `List<Object?>`, as the note says.
typedef NoneBesideContains = List<Object?>;

/// The second prefix item always matches contains, which admits none: only the first is admitted.
typedef NoneMatchedPrefix = List<num>;

/// A string of three characters would match contains: which the prefix item cannot be no type says.
typedef NoneMaybe = List<String>;

/// A string may or may not have three characters: whether the prefix item matches contains no type says.
typedef Undecided = List<String>;

/// One value prefixItems lists matches contains and one does not.
typedef Mixed = List<String>;

/// A number may or may not be an integer.
typedef Wider = List<num>;

/// A member's prefix item is a number, which contains never matches: strings follow it, as the note says.
typedef InMember = List<Object?>;

/// Where a member evaluates more prefix items than the schema's own, strings follow them too, as the note says.
typedef Longer = List<Object?>;

/// The second item always matches contains, whatever a member evaluates past it.
typedef PastMember = List<num>;

/// A member evaluates a string past the prefix item, which would match contains with three characters: no type says it.
typedef PastBranch = List<Object?>;
