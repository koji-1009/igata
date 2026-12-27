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

/// additionalProperties in a member evaluates every key, a required one too.
class AdditionalInMember {
  required Object? b;
  Map<String, Object?> additionalProperties;
}

/// contains in a member evaluates the items it matches where that member matches: all strings, or a number at most.
sealed class ContainsInMember { // oneOf
  ContainsInMemberStringList(List<String>),
  ContainsInMemberNumList(List<num>),
}

/// Without else, what then names is evaluated only where if admits the value: the keys left depend on it, so unevaluatedProperties is ignored, with a warning.
class ThenWithoutElse {
  String? kind;
  IgataOmittable<Object?> x;
}

/// Without an applicator unevaluatedProperties is additionalProperties: a required key outside properties has its type.
class WithoutApplicator {
  required String b;
  Map<String, String> additionalProperties;
}
