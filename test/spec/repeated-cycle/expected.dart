/// Items that are the type itself are a list of it: a sealed class can hold itself.
sealed class Expression { // anyOf
  ExpressionString(String),
  ExpressionList(List<Expression>),
}

/// The same after other items.
sealed class FilterGroup { // anyOf
  FilterGroupString(String),
  FilterGroupList(List<FilterGroup>),
}

sealed class InnerValue { // anyOf
  InnerValueString(String),
  InnerValueOuterList(OuterList),
}

/// And through another component that reaches back.
///
/// Min items: `4`
typedef OuterList = List<InnerValue>;

/// So are items that are lists of the type itself.
sealed class Matrix { // anyOf
  MatrixString(String),
  MatrixListList(List<List<Matrix>>),
}

/// A class can hold a list of itself too.
class Tree {
  /// Min items: `8`
  List<Tree>? children;
}

enum LeafValue {
  a('a'),
  b('b'),
}

/// Items of a component that does not reach back are a list of it.
///
/// Min items: `4`
typedef LeafRow = List<LeafValue>;
