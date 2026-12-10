/// additionalProperties that is no schema admits every value, as anything else read as a schema does, and evaluates the other keys: unevaluatedProperties beside it closes nothing.
class Open {
  String? a;
  required Object? b;
  Map<String, Object?> additionalProperties;
}
