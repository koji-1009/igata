enum MemberItem {
  a('a'),
}

/// A maxItems of an allOf member makes the array one item, which contains says: ["a"].
///
/// Max items: `1`
typedef Member = List<MemberItem>;

enum TargetItem {
  a('a'),
}

/// So does one a $ref reaches.
typedef Target = List<TargetItem>;

/// Max items: `1`
typedef One = List<Object?>;
