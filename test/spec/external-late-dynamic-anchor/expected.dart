/// Its count is the outermost also in a file that only what a $dynamicRef reaches refers to.
class Outer {
  OuterRow? row;
}

class OuterRow {
  OuterRowCell? cell;
}

class Row {
  Cell? cell;
}

class Cell {
  Total? total;
}

class Total {
  Count? count;
}

typedef Count = String;

class OuterRowCell {
  OuterRowCellTotal? total;
}

class OuterRowCellTotal {
  int? count;
}

typedef AnyCell = String;
