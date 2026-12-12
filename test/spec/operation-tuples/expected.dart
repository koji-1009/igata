class Pet {
  String? name;
}

// GET /rank
query getRank: GetRankOperation -> GetRankResult {
  /// A pet and its rank.
  200 GetRankResult200: (Pet, int) (application/json);
  unexpected GetRankResultUnexpected;
  other GetRankResultOther;
  dataOrThrow: (Pet, int);
  dataOrNull: (Pet, int)?;
}

// PUT /rank
mutation putRank: PutRankOperation -> PutRankResult {
  required (String, int) body; // application/json
  /// Stored.
  204 PutRankResult204;
  unexpected PutRankResultUnexpected;
  other PutRankResultOther;
  dataOrThrow: void;
}
