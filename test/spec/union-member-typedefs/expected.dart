class Person {
  String? name;
  String? email;
}

typedef Owner = Person;

typedef OwnerOrMap = Map<String, Object?>;

typedef OwnerOrAlike = Owner;

typedef OwnerOrClosed = Owner;

/// Min items: `2`
class Pair(String item1, int item2);

typedef PairAlias = Pair;

typedef PairOrAlike = PairAlias;

/// Max length: `5`
typedef Text = String;

/// A typedef of a primitive type is compared as that type.
typedef TextOrWord = Text;

typedef Ratio = num;

typedef RatioOrInt = Ratio;

class Settings {
  String? theme;
}

typedef Metadata = Map<String, Object?>;

typedef SettingsOrMetadata = Metadata;

typedef Texts = List<Text>;

/// So are those of the items of a list.
typedef TextsOrStrings = List<String>;

class Signed {
  required Text by;
}

/// And of the fields of a class.
typedef SignedOrAlike = Signed;
