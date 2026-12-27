/// Found through two $refs after it, the second of which leads to the $id the first needs.
typedef Mark = bool;

typedef MarkToo = Mark;

class Shape {
  num? side;
  num? other;
}

/// Its $ref resolves against the $id of the schema on the way.
class Line {
  Sku? sku;
}

typedef Sku = String;

/// Found through a $ref in another file, which no schema here leads through.
typedef Code = int;

/// The key headers is a schema's name here, so a property of it named default is a schema.
class Tag {
  String? default$; // 'default'
  Default? other;
}

typedef Default = String;
