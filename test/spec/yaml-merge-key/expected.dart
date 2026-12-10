typedef B = String;

/// The merge key is YAML 1.1's; in YAML 1.2 it is a key named <<, no keyword, so A admits any value.
typedef A = Object?;

/// A quoted << is a key named << in YAML 1.1 too, so it has no warning.
class Quoted {
  String? $; // '<<'
}
