/// Settings
class Account {
  AccountSettingsTheme? theme;
  AccountSettingsThemeOrString? font;
  AccountMode? mode;
}

class AccountSettingsTheme implements AccountSettingsThemeOrString {
  AccountSettingsThemeAccent? accent;
}

enum AccountSettingsThemeAccent {
  red('red'),
  blue('blue'),
}

sealed class AccountSettingsThemeOrString { // oneOf
  AccountSettingsTheme,
  AccountSettingsThemeOrStringString(String),
}

enum AccountMode {
  light('light'),
  dark('dark'),
}

class Person {
  String? name;
  String? email;
}

typedef Owner = Person;

class Writer {
  String? pen;
}

typedef Author = Writer;

/// Min items: `2`
class Leg(List<String> item1, int item2);

typedef Route = Leg;

class Image {
  String? url;
  int? width;
}

typedef Cover = Image;
