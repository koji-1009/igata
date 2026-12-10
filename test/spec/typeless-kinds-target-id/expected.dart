class KeyedInner {
  required Object? a;
}

typedef KeyedHolder = KeyedInner;

/// The member asks a key of objects only, through a $ref that resolves against its target's own $id: null passes it.
typedef PassedById = KeyedHolder?;

typedef ObjInner = Map<String, Object?>;

typedef ObjHolder = ObjInner;

/// The kind is said through it: minItems asks nothing of the object.
typedef SaidById = ObjHolder;
