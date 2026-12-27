/// A union whose member refers to it refers to its sealed class.
sealed class Json { // anyOf
  JsonString(String),
  JsonList(List<Json>),
}

/// So does one after other items.
sealed class FilterGroup { // anyOf
  FilterGroupString(String),
  FilterGroupList(List<FilterGroup>),
}

/// And one whose items are lists of it.
sealed class Matrix { // anyOf
  MatrixString(String),
  MatrixListList(List<List<Matrix>>),
}

/// So does a class among its members.
sealed class Expr { // oneOf
  ExprInt(int),
  ExprObject2,
}

class ExprObject2 implements Expr {
  required String op;
  List<Expr>? args;
}

class Row {
  Rows? children;
}

/// A typedef can refer to itself through a class.
typedef Rows = List<Row>;

class GridItem {
  Grid? sub;
}

/// An inline class too.
typedef Grid = List<GridItem>;

sealed class Inner { // anyOf
  InnerString(String),
  InnerOuter(Outer),
}

/// And through a union.
typedef Outer = List<Inner>;

/// Not without one: there it is a class that holds its value.
class Nested(List<Nested>);

/// It is a variant of the union inside it that has it as a member.
sealed class RichText implements LinkOrRichText { // oneOf, or null
  RichTextString(String),
  RichTextLinkOrRichTextList(List<LinkOrRichText?>),
}

sealed class LinkOrRichText { // oneOf
  Link,
  RichText,
}

class Link implements LinkOrRichText {
  required String url;
  IgataOmittable<RichText?> text;
}

sealed class LinesItem { // anyOf
  LinesItemString(String),
  LinesItemLines(List<LinesItem?>),
}

/// A union inside it that has this typedef as a member holds what is not null of it.
typedef Lines = List<LinesItem?>?;

/// Reaches the union that has it as a member before it is whole.
sealed class Many implements Value { // oneOf
  ManyValueList(List<Value>),
  ManyInt(int),
}

sealed class Value { // oneOf
  ValueString(String),
  Many,
}
