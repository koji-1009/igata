typedef Tags = List<String>;

/// In 3.0 too, a reference to an array stays, and the items it reads are its own.
///
/// Max items: `1`
typedef OneTag = Tags;

typedef TagsOrNull = List<String>?;

/// And so are those of a nullable array; null, which it admits, passes maxItems.
///
/// Max items: `1`
typedef OneOrNull = TagsOrNull;
