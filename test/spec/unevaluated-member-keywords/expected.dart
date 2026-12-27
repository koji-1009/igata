/// An allOf member's own unevaluatedProperties evaluates every key, so a required key is admitted, with its type.
class MemberEvaluatesAll {
  required String a;
  Map<String, String> additionalProperties;
}

/// An anyOf member's own unevaluatedProperties evaluates every key where that member matches.
class BranchEvaluatesAll {
  required String a;
  Map<String, String> additionalProperties;
}

/// contains in a member evaluates the items it matches where that member matches: all strings, or a number at most.
sealed class ContainsInMember { // oneOf
  ContainsInMemberStringList(List<String>),
  ContainsInMemberNumList(List<num>),
}

/// Without an applicator unevaluatedProperties is additionalProperties: a required key outside properties has its type.
class WithoutApplicator {
  required String b;
  Map<String, String> additionalProperties;
}
