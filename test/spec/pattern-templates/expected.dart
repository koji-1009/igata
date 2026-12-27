/// A pattern is no type but a note.
///
/// Pattern: `^https://`
typedef Prefix = String;

/// One of a fixed text lists it.
enum Exact {
  v1('v1'),
}

/// The note holds whatever characters it has.
///
/// Pattern: `` ^\$\{x\}`\\ ``
typedef Quoted = String;

/// A pattern ECMA-262 cannot read leaves the string as it is.
///
/// Pattern: `^(a`
typedef Unreadable = String;

/// The values enum lists that the pattern admits.
enum Listed {
  ab('ab'),
}

/// Another member's values that the pattern admits.
enum MemberValues {
  v1('v1'),
  v2A('v2-a'),
}

/// Two members' patterns both apply.
///
/// Pattern: `^a`
/// Pattern: `z$`
typedef Both = String;

/// Without type, values of the other kinds pass the pattern.
///
/// Pattern: `^a$`
typedef Typeless = Object?;

/// maxLength: 0 admits the empty string, which the pattern does not.
typedef Nothing = Never;
