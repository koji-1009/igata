/// Resources that refer to each other, each with a $dynamicAnchor of its own name: a $dynamicRef reaches the same schema through any of them.
class Author {
  Author? mentor;
  Book? book;
  Shop? shop;
}

class Book {
  Book? sequel;
  Author? author;
  Shop? shop;
}

class Shop {
  Shop? branch;
  Author? author;
  Book? book;
}
