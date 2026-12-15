class Base {
  String? id;
}

/// In 3.1, keywords next to $ref apply too.
class Ext {
  String? tag;
  required String id;
}

/// Only an annotation next to $ref.
typedef Described = Base;

/// readOnly next to $ref applies: base is returned, not sent.
class Holder {
  Base? base;
  /// description and deprecated next to $ref are read.
  @Deprecated('deprecated by the API description')
  Base? old;
  String? name;
}

/// readOnly next to $ref applies: base is returned, not sent.
class HolderInput {
  /// description and deprecated next to $ref are read.
  @Deprecated('deprecated by the API description')
  Base? old;
  String? name;
}

/// An ignored keyword next to $ref is reported, as it would apply.
typedef Negated = Base;

typedef AnyValue = Object?;

/// A target without type admits it.
typedef NegatedAny = AnyValue;

// POST /holders
mutation postHolders: PostHoldersOperation -> PostHoldersResult {
  HolderInput? body; // application/json
  /// Holder is sent: its write view leaves out base.
  204 PostHoldersResult204;
  unexpected PostHoldersResultUnexpected;
  other PostHoldersResultOther;
  future PostHoldersResultFuture;
  dataOrThrow: void;
}
