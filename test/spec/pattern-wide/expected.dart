/// A pattern is not typed: a prefix is String.
///
/// Pattern: `^x-.*`
typedef Prefixed = String;

/// So is a repetition.
///
/// Pattern: `^v[0-9]+`
typedef Versioned = String;

/// And a suffix.
///
/// Pattern: `.*\.json$`
typedef Json = String;

/// A patternProperties pattern beside additionalProperties false keys a map: its keys are not typed.
typedef PrefixedKeys = Map<String, String>;

/// Alternatives are String too.
///
/// Pattern: `^refs/(heads|tags|pull)/.*$`
typedef Ref = String;

/// So is a long count.
///
/// Pattern: `^sha256:[a-f0-9]{64}$`
typedef Digest = String;

/// And a sequence of counts.
///
/// Pattern: `^[0-9]{3}[a-z]{2}$`
typedef Coded = String;

/// Pattern: `^\d+\.\d+\.\d+$`
typedef Semver = String;

/// And a count without an end.
///
/// Pattern: `^[\w.-]+@[\w.-]+\.[a-z]{2,}$`
typedef Email = String;

/// Any patternProperties pattern keys a map too.
typedef WideKeys = Map<String, String>;

/// A lookahead is String too.
///
/// Pattern: `^(?=a)b`
typedef Lookahead = String;
