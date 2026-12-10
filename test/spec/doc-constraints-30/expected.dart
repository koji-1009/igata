/// Exclusive minimum: `0`
/// Maximum: `1`
typedef Positive = num;

/// Exclusive maximum: `10`
typedef Below = int;

typedef Lone = int;

/// Max length: `3`
typedef Constant = String;

class Owner {
  /// Only the description next to $ref is read in 3.0.
  Positive? positive;
}
