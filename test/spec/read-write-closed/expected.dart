class Advisory {
  String? id;
  required String summary;
  closed;
}

class AdvisoryInput {
  required String summary;
  closed to 'id', 'summary';
}

// POST /advisories
mutation createAdvisory: CreateAdvisoryOperation -> CreateAdvisoryResult {
  required AdvisoryInput body; // application/json
  /// Created.
  201 CreateAdvisoryResult201: Advisory (application/json);
  unexpected CreateAdvisoryResultUnexpected;
  other CreateAdvisoryResultOther;
  future CreateAdvisoryResultFuture;
  dataOrThrow: Advisory;
  dataOrNull: Advisory?;
}
