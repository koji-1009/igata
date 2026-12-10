/// Array keywords without type: an array.
typedef Items = List<String>;

/// A reference to an array without type stays, and the items it reads are its own.
///
/// Max items: `1`
typedef Short = Items;

typedef Tags = List<String>;

/// Annotations only.
typedef Documented = Object?;

/// An array reference beside a schema that admits any value stays.
typedef Labeled = Tags;

/// An array whose items meet a reference to it and add nothing to its type are it: a class that holds its value.
class Tree(List<Tree>);
