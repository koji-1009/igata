/// The OAS dialect is JSON Schema 2020-12.
typedef Base = List<String>;

/// So is a dated id of it, and 3.2's.
typedef Dated = String;

/// And JSON Schema 2020-12 itself.
///
/// Minimum: `1`
/// Maximum: `2`
typedef Plain = int;

/// With an empty fragment too.
typedef EmptyFragment = String;
