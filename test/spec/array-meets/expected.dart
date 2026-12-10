/// Unions meet member by member, so items read as the arrays both admit.
sealed class Value { // oneOf
  ValueString(String),
  ValueStringList(List<String>),
}

/// null meets null.
///
/// Min items: `1`
typedef OrNull = List<String>?;

/// An array meets each member of a union, whose lengths leave it a list.
typedef OneOfLengths = List<String>;

typedef Tags = List<String>;

/// Min items: `1`
typedef MinOne = List<Object?>;

/// A reference stays, and the items it reads are its own.
///
/// Max items: `1`
typedef RefLength = Tags;

/// Of two references, the one the other adds nothing to stays.
typedef Refs = Tags;

/// Max items: `3`
typedef MaxThree = List<String>;

/// Min items: `2`
typedef AtLeastTwo = MinOne;

/// Max items: `2`
typedef AtMostTwo = MaxThree;

/// A property both members have meets as its arrays do.
class Steps {
  /// Steps of the job.
  required List<StepsStepsItem> steps;
}

class StepsStepsItem {
  String? name;
  int? number;
}
