/// The nickname, documented where it is declared.
///
/// Max length: `9`
typedef Nick = String?;

/// A property that refers to it notes only what is beside its $ref.
class Profile {
  /// Min length: `2`
  IgataOmittable<Nick> nick;
}
