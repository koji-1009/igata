class Pet {
  String? name;
}

/// Min items: `2`
class GetRankResponse200(Pet item1, int item2);

/// Min items: `2`
class PutRankRequest(String item1, int item2);

// GET /rank
query getRank: GetRankOperation -> GetRankResult {
  /// A pet and its rank.
  200 GetRankResult200: GetRankResponse200 (application/json);
  unexpected GetRankResultUnexpected;
  other GetRankResultOther;
  future GetRankResultFuture;
  dataOrThrow: GetRankResponse200;
  dataOrNull: GetRankResponse200?;
}

// PUT /rank
mutation putRank: PutRankOperation -> PutRankResult {
  required PutRankRequest body; // application/json
  /// Stored.
  204 PutRankResult204;
  unexpected PutRankResultUnexpected;
  other PutRankResultOther;
  future PutRankResultFuture;
  dataOrThrow: void;
}
