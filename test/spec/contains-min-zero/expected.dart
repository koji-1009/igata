/// Every item matches and none need to: any array, and without type any other value.
typedef Any = Object?;

/// No item needs to match and any number may: contains asks nothing, so without type any value passes.
typedef Unasked = Object?;

/// No item needs to match, so no length is asked; how many may match cannot be typed, and without type any other value passes.
typedef Optional = Object?;
