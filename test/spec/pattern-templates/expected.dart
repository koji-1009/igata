/// Pattern: `^https://`
typedef Prefix = String;

/// Pattern: `\.json$`
typedef Suffix = String;

enum Exact {
  v1('v1'),
}

/// Pattern: `beta`
typedef Inside = String;

/// Pattern: `^(ab|cd)-`
typedef Either = String;

/// Each alternative has its own anchors.
///
/// Pattern: `^a|b$`
typedef Anchors = String;

/// Pattern: `^[0-9]{2}$`
typedef Digits = String;

/// Pattern: `^a\.b\/c\u0041\x42\t`
typedef Escapes = String;

/// Pattern: `^v?1(-rc)?$`
typedef Optional = String;

/// Pattern: `^[a-c\d_][\-.]$`
typedef Classes = String;

/// [\s\S]* is any text, line breaks included.
///
/// Pattern: `^a[\s\S]*z$`
typedef AnyText = String;

/// Pattern: `^x{2,3}$`
typedef Counted = String;

/// A pattern is no type, whatever characters it holds.
///
/// Pattern: `` ^\$\{x\}`\\ ``
typedef Quoted = String;

/// Nor one with a dot, which does not match line breaks.
///
/// Pattern: `^a.*$`
typedef Dot = String;

/// Nor one that repeats a class.
///
/// Pattern: `^[a-z]+$`
typedef Repeated = String;

/// Pattern: `\bword`
typedef Boundary = String;

/// Pattern: `^(?=a)`
typedef Lookahead = String;

/// Nor one of many strings.
///
/// Pattern: `^\d{5}$`
typedef TooMany = String;

/// Or of fewer.
///
/// Pattern: `^\d{4}$`
typedef AtLimit = String;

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

/// A member's pattern applies to the strings type says.
///
/// Pattern: `^x-`
typedef Member = String;

/// Two members' patterns both apply.
///
/// Pattern: `^a`
/// Pattern: `z$`
typedef Both = String;

/// Pattern: `^id_`
typedef Nullable = String?;

/// Without type, values of the other kinds pass the pattern.
///
/// Pattern: `^a$`
typedef Typeless = Object?;

/// maxLength: 0 admits the empty string, which the pattern does not.
typedef Nothing = Never;
