/// Array keywords without type ask only of arrays: the other kinds pass them.
sealed class Items { // oneOf, or null
  ItemsMap(Map<String, Object?>),
  ItemsStringList(List<String>),
  ItemsString(String),
  ItemsNum(num),
  ItemsBool(bool),
}

/// A reference to such a schema stays, and the items it reads are its own.
///
/// Max items: `1`
typedef Short = Items?;

typedef Tags = List<String>;

/// Annotations only.
typedef Documented = Object?;

/// An array reference beside a schema that admits any value stays.
typedef Labeled = Tags;

/// An array whose items meet a reference to it and add nothing to its type are it: a class that holds its value.
class Tree(List<Tree>);
