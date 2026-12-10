typedef Tags = List<String>;

typedef Pair = List<Object?>;

/// Names arrays through $dynamicRef.
typedef DynamicTags = Tags;

/// Its items read as DynamicTags says.
typedef TagPair = DynamicTags;

typedef TagsInner = List<String>;

/// Names arrays through a $ref that resolves against its own $id.
typedef TagsHolder = TagsInner;

/// Its items read as TagsHolder says.
typedef HeldPair = TagsHolder;
