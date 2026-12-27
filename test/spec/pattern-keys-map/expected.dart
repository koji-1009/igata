/// patternProperties of one type beside additionalProperties false are a map of it: its keys are not typed.
typedef OneType = Map<String, String>;

/// Patterns of different types are `Map<String, Object?>`, with a note.
typedef Differing = Map<String, Object?>;

/// So are a pattern and additionalProperties that differ; propertyNames is ignored, with a warning.
typedef Named = Map<String, Object?>;

/// Properties beside propertyNames are fields; propertyNames is ignored, with a warning.
class NamedFields {
  int? a00X; // 'a00-x'
  Map<String, String> additionalProperties;
}

/// So are patterns all keys must match.
typedef NamedTwice = Map<String, String>;
